import Foundation
import SwiftUI

// MARK: - AppTask Model

struct AppTask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var notes: String?
    var dueDate: Date?
    var dueTime: Date?
    var priority: TaskPriority
    var isCompleted: Bool
    var completedDate: Date?
    var subtasks: [Subtask]
    var tags: [String]
    var listName: String
    var source: TaskSource
    var remindAt: Date?
    var attachmentURLs: [URL]

    init(
        id: UUID = UUID(),
        title: String,
        notes: String? = nil,
        dueDate: Date? = nil,
        dueTime: Date? = nil,
        priority: TaskPriority = .none,
        isCompleted: Bool = false,
        completedDate: Date? = nil,
        subtasks: [Subtask] = [],
        tags: [String] = [],
        listName: String = "Tasks",
        source: TaskSource = .local,
        remindAt: Date? = nil,
        attachmentURLs: [URL] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.dueTime = dueTime
        self.priority = priority
        self.isCompleted = isCompleted
        self.completedDate = completedDate
        self.subtasks = subtasks
        self.tags = tags
        self.listName = listName
        self.source = source
        self.remindAt = remindAt
        self.attachmentURLs = attachmentURLs
    }

    var isOverdue: Bool {
        guard !isCompleted, let due = dueDate else { return false }
        return due < Calendar.current.startOfDay(for: Date())
    }

    var isDueToday: Bool {
        guard let due = dueDate else { return false }
        return Calendar.current.isDateInToday(due)
    }

    var completionProgress: Double {
        guard !subtasks.isEmpty else { return isCompleted ? 1.0 : 0.0 }
        let completed = subtasks.filter(\.isCompleted).count
        return Double(completed) / Double(subtasks.count)
    }
}

// MARK: - TaskPriority

enum TaskPriority: Int, Codable, CaseIterable, Hashable {
    case none = 0
    case low = 1
    case medium = 2
    case high = 3

    var label: String {
        switch self {
        case .none: return "None"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        }
    }

    var color: Color {
        switch self {
        case .none: return .gray
        case .low: return .blue
        case .medium: return .orange
        case .high: return .red
        }
    }

    var icon: String {
        switch self {
        case .none: return "minus"
        case .low: return "arrow.down"
        case .medium: return "equal"
        case .high: return "arrow.up"
        }
    }
}

// MARK: - Subtask

struct Subtask: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var isCompleted: Bool

    init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

// MARK: - TaskSource

enum TaskSource: String, Codable, CaseIterable {
    case local = "Local"
    case google = "Google Tasks"
    case microsoft = "Microsoft To Do"

    var icon: String {
        switch self {
        case .local: return "checkmark.circle"
        case .google: return "g.circle.fill"
        case .microsoft: return "m.circle.fill"
        }
    }
}

// MARK: - TaskList

struct TaskList: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var colorHex: String
    var icon: String
    var isDefault: Bool

    init(id: UUID = UUID(), name: String, colorHex: String = "#4A90E2", icon: String = "list.bullet", isDefault: Bool = false) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.icon = icon
        self.isDefault = isDefault
    }

    var color: Color { Color(hex: colorHex) ?? .blue }

    static let defaults: [TaskList] = [
        TaskList(name: "Tasks", colorHex: "#4A90E2", icon: "checkmark.circle.fill", isDefault: true),
        TaskList(name: "Personal", colorHex: "#7B68EE", icon: "person.fill"),
        TaskList(name: "Work", colorHex: "#FF6B6B", icon: "briefcase.fill"),
        TaskList(name: "Shopping", colorHex: "#4ECDC4", icon: "cart.fill")
    ]
}
