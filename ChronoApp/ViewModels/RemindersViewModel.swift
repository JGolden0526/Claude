import Foundation
import SwiftUI
import UserNotifications

// MARK: - RemindersViewModel

@MainActor
final class RemindersViewModel: ObservableObject {

    // MARK: - Published State

    @Published var reminders: [AppReminder] = []
    @Published var filterMode: ReminderFilterMode = .all
    @Published var searchText: String = ""
    @Published var isLoading = false
    @Published var error: String?
    @Published var showAddReminder = false
    @Published var selectedReminder: AppReminder?

    // MARK: - Dependencies

    private let eventKitService = EventKitService.shared
    private let storageKey = "chrono.reminders"

    init() {
        loadFromStorage()
        Task {
            await requestNotificationPermission()
            await loadReminders()
        }
    }

    // MARK: - Filtered Reminders

    var filteredReminders: [AppReminder] {
        var result = reminders

        switch filterMode {
        case .all: result = result.filter { !$0.isCompleted }
        case .today: result = result.filter { $0.isDueToday && !$0.isCompleted }
        case .scheduled: result = result.filter { $0.dueDate != nil && !$0.isCompleted }
        case .overdue: result = result.filter { $0.isOverdue }
        case .completed: result = result.filter { $0.isCompleted }
        case .dueSoon: result = result.filter { $0.isDueSoon }
        }

        if !searchText.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                ($0.notes?.localizedCaseInsensitiveContains(searchText) ?? false)
            }
        }

        return result.sorted {
            guard let d1 = $0.dueDate else { return false }
            guard let d2 = $1.dueDate else { return true }
            return d1 < d2
        }
    }

    var todayCount: Int { reminders.filter { $0.isDueToday && !$0.isCompleted }.count }
    var overdueCount: Int { reminders.filter { $0.isOverdue }.count }
    var dueSoonCount: Int { reminders.filter { $0.isDueSoon }.count }

    var remindersByList: [String: [AppReminder]] {
        Dictionary(grouping: reminders.filter { !$0.isCompleted }) { $0.listName }
    }

    // MARK: - CRUD

    func addReminder(_ reminder: AppReminder) async {
        reminders.insert(reminder, at: 0)
        saveToStorage()
        await scheduleNotification(for: reminder)

        if eventKitService.isRemindersAuthorized {
            do {
                try eventKitService.saveReminder(reminder)
            } catch {
                self.error = "Failed to save to Reminders: \(error.localizedDescription)"
            }
        }
    }

    func updateReminder(_ reminder: AppReminder) async {
        if let idx = reminders.firstIndex(where: { $0.id == reminder.id }) {
            reminders[idx] = reminder
            saveToStorage()
            await cancelNotification(for: reminder)
            await scheduleNotification(for: reminder)
        }
    }

    func toggleCompletion(_ reminder: AppReminder) async {
        if let idx = reminders.firstIndex(where: { $0.id == reminder.id }) {
            reminders[idx].isCompleted.toggle()
            reminders[idx].completedDate = reminders[idx].isCompleted ? Date() : nil
            saveToStorage()

            if reminders[idx].isCompleted {
                await cancelNotification(for: reminder)
            }
        }
    }

    func deleteReminder(_ reminder: AppReminder) async {
        reminders.removeAll { $0.id == reminder.id }
        saveToStorage()
        await cancelNotification(for: reminder)

        if eventKitService.isRemindersAuthorized,
           let identifier = reminder.ekReminderIdentifier {
            try? eventKitService.deleteReminder(identifier: identifier)
        }
    }

    // MARK: - Quick Reminder Creation (from NL)

    func createReminder(from parseResult: NLParseResult) async {
        let reminder = AppReminder(
            title: parseResult.title,
            dueDate: parseResult.date,
            priority: parseResult.priority.reminderPriority,
            alerts: parseResult.date.map { [ReminderAlert(triggerDate: $0)] } ?? []
        )
        await addReminder(reminder)
    }

    // MARK: - Load from EventKit

    func loadReminders() async {
        isLoading = true

        guard await eventKitService.requestRemindersAccess() else {
            isLoading = false
            return
        }

        let ekReminders = await eventKitService.fetchReminders()
        for ekReminder in ekReminders {
            if !reminders.contains(where: {
                $0.ekReminderIdentifier == ekReminder.ekReminderIdentifier
            }) {
                reminders.append(ekReminder)
            }
        }

        saveToStorage()
        isLoading = false
    }

    // MARK: - Notifications

    private func requestNotificationPermission() async {
        let center = UNUserNotificationCenter.current()
        try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    private func scheduleNotification(for reminder: AppReminder) async {
        guard let dueDate = reminder.dueDate, dueDate > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Reminder"
        content.body = reminder.title
        content.sound = .default
        if let notes = reminder.notes, !notes.isEmpty {
            content.subtitle = notes
        }

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: dueDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: "reminder-\(reminder.id.uuidString)",
            content: content,
            trigger: trigger
        )

        try? await UNUserNotificationCenter.current().add(request)
    }

    private func cancelNotification(for reminder: AppReminder) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["reminder-\(reminder.id.uuidString)"]
        )
    }

    // MARK: - Persistence

    private func saveToStorage() {
        guard let data = try? JSONEncoder().encode(reminders) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadFromStorage() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([AppReminder].self, from: data) else { return }
        reminders = saved
    }
}

// MARK: - ReminderFilterMode

enum ReminderFilterMode: String, CaseIterable {
    case all = "All"
    case today = "Today"
    case scheduled = "Scheduled"
    case dueSoon = "Due Soon"
    case overdue = "Overdue"
    case completed = "Completed"

    var icon: String {
        switch self {
        case .all: return "bell"
        case .today: return "sun.max"
        case .scheduled: return "calendar"
        case .dueSoon: return "clock"
        case .overdue: return "exclamationmark.triangle"
        case .completed: return "checkmark.circle"
        }
    }
}
