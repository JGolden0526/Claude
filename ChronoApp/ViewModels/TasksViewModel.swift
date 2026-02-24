import Foundation
import SwiftUI
import Combine

// MARK: - TasksViewModel

@MainActor
final class TasksViewModel: ObservableObject {

    // MARK: - Published State

    @Published var tasks: [AppTask] = []
    @Published var taskLists: [TaskList] = TaskList.defaults
    @Published var selectedList: TaskList?
    @Published var filterMode: TaskFilterMode = .all
    @Published var sortMode: TaskSortMode = .dueDate
    @Published var searchText: String = ""
    @Published var isLoading = false
    @Published var error: String?
    @Published var showAddTask = false
    @Published var selectedTask: AppTask?

    // MARK: - Dependencies

    private let googleService = GoogleCalendarService.shared
    private let microsoftService = MicrosoftGraphService.shared
    let authService = AuthService.shared
    private let storageKey = "chrono.tasks"

    init() {
        loadFromStorage()
        Task { await loadRemoteTasks() }
    }

    // MARK: - Filtered Tasks

    var filteredTasks: [AppTask] {
        var result = tasks

        // List filter
        if let list = selectedList {
            result = result.filter { $0.listName == list.name }
        }

        // Mode filter
        switch filterMode {
        case .all: result = result.filter { !$0.isCompleted }
        case .today: result = result.filter { $0.isDueToday && !$0.isCompleted }
        case .upcoming: result = result.filter { !$0.isCompleted && ($0.dueDate == nil || $0.dueDate! >= Date()) }
        case .overdue: result = result.filter { $0.isOverdue }
        case .completed: result = result.filter { $0.isCompleted }
        case .highPriority: result = result.filter { $0.priority == .high && !$0.isCompleted }
        }

        // Search filter
        if !searchText.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                ($0.notes?.localizedCaseInsensitiveContains(searchText) ?? false) ||
                $0.tags.contains { $0.localizedCaseInsensitiveContains(searchText) }
            }
        }

        // Sort
        switch sortMode {
        case .dueDate:
            result.sort {
                guard let d1 = $0.dueDate else { return false }
                guard let d2 = $1.dueDate else { return true }
                return d1 < d2
            }
        case .priority:
            result.sort { $0.priority.rawValue > $1.priority.rawValue }
        case .title:
            result.sort { $0.title < $1.title }
        case .created:
            break // Already in insertion order
        }

        return result
    }

    var tasksByList: [String: [AppTask]] {
        Dictionary(grouping: tasks.filter { !$0.isCompleted }) { $0.listName }
    }

    var todayCount: Int { tasks.filter { $0.isDueToday && !$0.isCompleted }.count }
    var overdueCount: Int { tasks.filter { $0.isOverdue }.count }
    var upcomingCount: Int { tasks.filter { !$0.isCompleted && ($0.dueDate == nil || $0.dueDate! > Date()) }.count }

    var allTags: [String] {
        Array(Set(tasks.flatMap { $0.tags })).sorted()
    }

    // MARK: - CRUD

    func addTask(_ task: AppTask) async {
        tasks.insert(task, at: 0)
        saveToStorage()

        // Sync to remote
        if task.source == .google || authService.connectedAccounts.contains(where: { $0.provider == .google && $0.syncTasks }) {
            do {
                let id = try await googleService.createTask(task)
                if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
                    tasks[idx].listName = "Google Tasks"
                }
                _ = id
                saveToStorage()
            } catch {
                self.error = "Failed to sync to Google: \(error.localizedDescription)"
            }
        }
    }

    func updateTask(_ task: AppTask) {
        if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[idx] = task
            saveToStorage()
        }
    }

    func toggleCompletion(_ task: AppTask) {
        if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
            tasks[idx].isCompleted.toggle()
            tasks[idx].completedDate = tasks[idx].isCompleted ? Date() : nil
            saveToStorage()
        }
    }

    func deleteTask(_ task: AppTask) {
        tasks.removeAll { $0.id == task.id }
        saveToStorage()
    }

    func deleteTasks(at offsets: IndexSet, from list: [AppTask]) {
        let toDelete = offsets.map { list[$0] }
        toDelete.forEach { deleteTask($0) }
    }

    func addSubtask(to task: AppTask, title: String) {
        guard let idx = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        let subtask = Subtask(title: title)
        tasks[idx].subtasks.append(subtask)
        saveToStorage()
    }

    func toggleSubtask(taskID: UUID, subtaskID: UUID) {
        guard let taskIdx = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        if let subIdx = tasks[taskIdx].subtasks.firstIndex(where: { $0.id == subtaskID }) {
            tasks[taskIdx].subtasks[subIdx].isCompleted.toggle()
            saveToStorage()
        }
    }

    // MARK: - Task Lists

    func addList(name: String, colorHex: String = "#4A90E2", icon: String = "list.bullet") {
        let list = TaskList(name: name, colorHex: colorHex, icon: icon)
        taskLists.append(list)
        saveToStorage()
    }

    func deleteList(_ list: TaskList) {
        guard !list.isDefault else { return }
        taskLists.removeAll { $0.id == list.id }
        tasks.removeAll { $0.listName == list.name }
        saveToStorage()
    }

    // MARK: - Quick Task Creation (from NL)

    func createTask(from parseResult: NLParseResult) async {
        let task = AppTask(
            title: parseResult.title,
            dueDate: parseResult.date,
            priority: parseResult.priority.taskPriority,
            listName: "Tasks",
            source: .local
        )
        await addTask(task)
    }

    // MARK: - Remote Loading

    func loadRemoteTasks() async {
        isLoading = true

        if authService.connectedAccounts.contains(where: { $0.provider == .google && $0.isConnected && $0.syncTasks }) {
            do {
                let remoteTasks = try await googleService.fetchTasks()
                mergeTasks(remoteTasks)
            } catch {
                self.error = "Google Tasks: \(error.localizedDescription)"
            }
        }

        if authService.connectedAccounts.contains(where: { $0.provider == .microsoft && $0.isConnected && $0.syncTasks }) {
            do {
                let remoteTasks = try await microsoftService.fetchTasks()
                mergeTasks(remoteTasks)
            } catch {
                self.error = "Microsoft To Do: \(error.localizedDescription)"
            }
        }

        isLoading = false
    }

    private func mergeTasks(_ remoteTasks: [AppTask]) {
        for remoteTask in remoteTasks {
            if !tasks.contains(where: { $0.title == remoteTask.title && $0.source == remoteTask.source }) {
                tasks.append(remoteTask)
            }
        }
        saveToStorage()
    }

    // MARK: - Persistence

    private func saveToStorage() {
        guard let data = try? JSONEncoder().encode(tasks) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadFromStorage() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([AppTask].self, from: data) else { return }
        tasks = saved
    }
}

// MARK: - Filter/Sort Enums

enum TaskFilterMode: String, CaseIterable {
    case all = "All"
    case today = "Today"
    case upcoming = "Upcoming"
    case overdue = "Overdue"
    case highPriority = "High Priority"
    case completed = "Completed"

    var icon: String {
        switch self {
        case .all: return "list.bullet"
        case .today: return "sun.max"
        case .upcoming: return "calendar"
        case .overdue: return "exclamationmark.triangle"
        case .highPriority: return "arrow.up"
        case .completed: return "checkmark.circle"
        }
    }
}

enum TaskSortMode: String, CaseIterable {
    case dueDate = "Due Date"
    case priority = "Priority"
    case title = "Title"
    case created = "Created"
}
