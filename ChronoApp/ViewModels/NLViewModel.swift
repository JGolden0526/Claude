import Foundation
import SwiftUI
import Combine

// MARK: - NLViewModel

@MainActor
final class NLViewModel: ObservableObject {

    // MARK: - Published State

    @Published var inputText: String = ""
    @Published var parseResult: NLParseResult?
    @Published var isProcessing = false
    @Published var isExpanded = false
    @Published var selectedType: EntryType = .event
    @Published var suggestions: [String] = []
    @Published var recentInputs: [String] = []
    @Published var showResult = false
    @Published var successMessage: String?

    // MARK: - Dependencies

    private let parser = NLParserService()
    private var parseTask: Task<Void, Never>?
    private let storageKey = "chrono.recentInputs"

    var calendarViewModel: CalendarViewModel?
    var tasksViewModel: TasksViewModel?
    var remindersViewModel: RemindersViewModel?

    init() {
        loadRecentInputs()
    }

    // MARK: - Input Handling

    func processInput() {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }

        parseTask?.cancel()
        isProcessing = true

        parseTask = Task {
            try? await Task.sleep(nanoseconds: 200_000_000) // 200ms debounce
            guard !Task.isCancelled else { return }

            let result = parser.parse(text)
            parseResult = result
            selectedType = result.type
            isProcessing = false
            showResult = true
        }
    }

    func updateSuggestions() {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else {
            suggestions = []
            return
        }
        suggestions = parser.suggestions(for: text)
    }

    func selectSuggestion(_ suggestion: String) {
        inputText = suggestion
        processInput()
    }

    func clearInput() {
        inputText = ""
        parseResult = nil
        showResult = false
        suggestions = []
        isExpanded = false
    }

    // MARK: - Entry Creation

    func createEntry() async {
        guard let result = parseResult else { return }

        var adjustedResult = result
        adjustedResult.type = selectedType

        switch selectedType {
        case .event:
            await calendarViewModel?.createEvent(from: adjustedResult)
            successMessage = "Event added to Calendar"
        case .task:
            await tasksViewModel?.createTask(from: adjustedResult)
            successMessage = "Task added to Tasks"
        case .reminder:
            await remindersViewModel?.createReminder(from: adjustedResult)
            successMessage = "Reminder added"
        }

        saveRecentInput(inputText)
        clearInput()

        // Auto-hide success message
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            successMessage = nil
        }
    }

    func createAs(type: EntryType) async {
        selectedType = type
        await createEntry()
    }

    // MARK: - Recent Inputs

    private func saveRecentInput(_ text: String) {
        recentInputs.removeAll { $0 == text }
        recentInputs.insert(text, at: 0)
        if recentInputs.count > 10 { recentInputs = Array(recentInputs.prefix(10)) }

        if let data = try? JSONEncoder().encode(recentInputs) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func loadRecentInputs() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([String].self, from: data) else { return }
        recentInputs = saved
    }

    func clearRecentInputs() {
        recentInputs = []
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    // MARK: - Parse Result Helpers

    var parsedDateDisplay: String? {
        guard let date = parseResult?.date else { return nil }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = date.hour == 0 && date.minute == 0 ? .none : .short
        return formatter.string(from: date)
    }

    var parsedEndDateDisplay: String? {
        guard let date = parseResult?.endDate else { return nil }
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var typeColor: Color {
        switch selectedType {
        case .event: return .blue
        case .task: return .orange
        case .reminder: return .purple
        }
    }
}
