import Foundation

// MARK: - NLParseResult

struct NLParseResult {
    var originalText: String
    var type: EntryType
    var title: String
    var date: Date?
    var endDate: Date?
    var location: String?
    var notes: String?
    var priority: ParsedPriority
    var duration: TimeInterval?
    var recurrence: ParsedRecurrence?
    var people: [String]
    var confidence: Double

    init(originalText: String) {
        self.originalText = originalText
        self.type = .event
        self.title = originalText
        self.date = nil
        self.endDate = nil
        self.location = nil
        self.notes = nil
        self.priority = .none
        self.duration = nil
        self.recurrence = nil
        self.people = []
        self.confidence = 0.0
    }

    var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

// MARK: - EntryType

enum EntryType: String, CaseIterable {
    case event = "Event"
    case task = "Task"
    case reminder = "Reminder"

    var icon: String {
        switch self {
        case .event: return "calendar"
        case .task: return "checkmark.circle"
        case .reminder: return "bell"
        }
    }

    var description: String {
        switch self {
        case .event: return "Add to Calendar"
        case .task: return "Add to Tasks"
        case .reminder: return "Add to Reminders"
        }
    }
}

// MARK: - ParsedPriority

enum ParsedPriority: String {
    case none, low, medium, high

    var taskPriority: TaskPriority {
        switch self {
        case .none: return .none
        case .low: return .low
        case .medium: return .medium
        case .high: return .high
        }
    }

    var reminderPriority: ReminderPriority {
        switch self {
        case .none: return .none
        case .low: return .low
        case .medium: return .medium
        case .high: return .high
        }
    }
}

// MARK: - ParsedRecurrence

struct ParsedRecurrence {
    var frequency: RecurrenceRule.RecurrenceFrequency
    var interval: Int

    static func from(_ text: String) -> ParsedRecurrence? {
        let lowercased = text.lowercased()
        if lowercased.contains("every day") || lowercased.contains("daily") {
            return ParsedRecurrence(frequency: .daily, interval: 1)
        } else if lowercased.contains("every week") || lowercased.contains("weekly") {
            return ParsedRecurrence(frequency: .weekly, interval: 1)
        } else if lowercased.contains("every other week") || lowercased.contains("biweekly") {
            return ParsedRecurrence(frequency: .biweekly, interval: 1)
        } else if lowercased.contains("every month") || lowercased.contains("monthly") {
            return ParsedRecurrence(frequency: .monthly, interval: 1)
        } else if lowercased.contains("every year") || lowercased.contains("yearly") || lowercased.contains("annually") {
            return ParsedRecurrence(frequency: .yearly, interval: 1)
        }
        return nil
    }
}
