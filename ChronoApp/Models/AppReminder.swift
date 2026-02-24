import Foundation
import SwiftUI
import EventKit
import CoreLocation

// MARK: - AppReminder Model

struct AppReminder: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var notes: String?
    var dueDate: Date?
    var isCompleted: Bool
    var completedDate: Date?
    var priority: ReminderPriority
    var alerts: [ReminderAlert]
    var listName: String
    var ekReminderIdentifier: String?
    var url: URL?
    var locationTrigger: LocationTrigger?

    init(
        id: UUID = UUID(),
        title: String,
        notes: String? = nil,
        dueDate: Date? = nil,
        isCompleted: Bool = false,
        completedDate: Date? = nil,
        priority: ReminderPriority = .none,
        alerts: [ReminderAlert] = [],
        listName: String = "Reminders",
        ekReminderIdentifier: String? = nil,
        url: URL? = nil,
        locationTrigger: LocationTrigger? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.completedDate = completedDate
        self.priority = priority
        self.alerts = alerts
        self.listName = listName
        self.ekReminderIdentifier = ekReminderIdentifier
        self.url = url
        self.locationTrigger = locationTrigger
    }

    var isOverdue: Bool {
        guard !isCompleted, let due = dueDate else { return false }
        return due < Date()
    }

    var isDueToday: Bool {
        guard let due = dueDate else { return false }
        return Calendar.current.isDateInToday(due)
    }

    var isDueSoon: Bool {
        guard let due = dueDate, !isCompleted else { return false }
        return due.timeIntervalSinceNow < 3600 && due > Date()
    }
}

// MARK: - ReminderPriority

enum ReminderPriority: Int, Codable, CaseIterable, Hashable {
    case none = 0
    case low = 1
    case medium = 5
    case high = 9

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
}

// MARK: - ReminderAlert

struct ReminderAlert: Identifiable, Codable, Hashable {
    let id: UUID
    var triggerDate: Date?
    var offsetMinutes: Int?

    init(id: UUID = UUID(), triggerDate: Date? = nil, offsetMinutes: Int? = nil) {
        self.id = id
        self.triggerDate = triggerDate
        self.offsetMinutes = offsetMinutes
    }
}

// MARK: - LocationTrigger

struct LocationTrigger: Codable, Hashable {
    var latitude: Double
    var longitude: Double
    var radius: Double
    var title: String
    var triggerOnArrival: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

// MARK: - EKReminder Conversion

extension AppReminder {
    init(from ekReminder: EKReminder) {
        self.id = UUID()
        self.title = ekReminder.title ?? "Untitled"
        self.notes = ekReminder.notes
        self.isCompleted = ekReminder.isCompleted
        self.completedDate = ekReminder.completionDate
        self.listName = ekReminder.calendar?.title ?? "Reminders"
        self.ekReminderIdentifier = ekReminder.calendarItemIdentifier
        self.url = ekReminder.url

        if let dueDateComponents = ekReminder.dueDateComponents {
            self.dueDate = Calendar.current.date(from: dueDateComponents)
        }

        switch ekReminder.priority {
        case 1: self.priority = .high
        case 5: self.priority = .medium
        case 9: self.priority = .low
        default: self.priority = .none
        }

        self.alerts = ekReminder.alarms?.compactMap { alarm in
            ReminderAlert(id: UUID(), triggerDate: alarm.absoluteDate)
        } ?? []

        self.locationTrigger = nil
    }
}
