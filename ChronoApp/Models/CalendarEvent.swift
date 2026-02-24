import Foundation
import SwiftUI
import EventKit

// MARK: - CalendarEvent Model

struct CalendarEvent: Identifiable, Codable, Hashable {
    let id: UUID
    var title: String
    var startDate: Date
    var endDate: Date
    var location: String?
    var notes: String?
    var isAllDay: Bool
    var calendarIdentifier: String?
    var colorHex: String
    var source: EventSource
    var recurrenceRule: RecurrenceRule?
    var url: URL?
    var attendees: [Attendee]
    var ekEventIdentifier: String?

    init(
        id: UUID = UUID(),
        title: String,
        startDate: Date,
        endDate: Date? = nil,
        location: String? = nil,
        notes: String? = nil,
        isAllDay: Bool = false,
        calendarIdentifier: String? = nil,
        colorHex: String = "#4A90E2",
        source: EventSource = .local,
        recurrenceRule: RecurrenceRule? = nil,
        url: URL? = nil,
        attendees: [Attendee] = [],
        ekEventIdentifier: String? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate ?? startDate.addingTimeInterval(3600)
        self.location = location
        self.notes = notes
        self.isAllDay = isAllDay
        self.calendarIdentifier = calendarIdentifier
        self.colorHex = colorHex
        self.source = source
        self.recurrenceRule = recurrenceRule
        self.url = url
        self.attendees = attendees
        self.ekEventIdentifier = ekEventIdentifier
    }

    var color: Color {
        Color(hex: colorHex) ?? .blue
    }

    var duration: TimeInterval {
        endDate.timeIntervalSince(startDate)
    }

    var formattedDuration: String {
        let hours = Int(duration / 3600)
        let minutes = Int((duration.truncatingRemainder(dividingBy: 3600)) / 60)
        if hours > 0 && minutes > 0 { return "\(hours)h \(minutes)m" }
        if hours > 0 { return "\(hours)h" }
        return "\(minutes)m"
    }
}

// MARK: - EventSource

enum EventSource: String, Codable, CaseIterable {
    case local = "Local"
    case google = "Google"
    case microsoft = "Microsoft"
    case icloud = "iCloud"

    var icon: String {
        switch self {
        case .local: return "calendar"
        case .google: return "g.circle.fill"
        case .microsoft: return "m.circle.fill"
        case .icloud: return "icloud.fill"
        }
    }

    var color: Color {
        switch self {
        case .local: return .blue
        case .google: return .red
        case .microsoft: return Color(hex: "#0078D4") ?? .blue
        case .icloud: return .gray
        }
    }
}

// MARK: - RecurrenceRule

struct RecurrenceRule: Codable, Hashable {
    var frequency: RecurrenceFrequency
    var interval: Int
    var endDate: Date?
    var occurrenceCount: Int?
    var daysOfWeek: [Int]?

    enum RecurrenceFrequency: String, Codable {
        case daily, weekly, biweekly, monthly, yearly
    }
}

// MARK: - Attendee

struct Attendee: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var email: String
    var status: AttendeeStatus

    enum AttendeeStatus: String, Codable {
        case accepted, declined, tentative, pending
    }
}

// MARK: - EKEvent Conversion

extension CalendarEvent {
    init(from ekEvent: EKEvent) {
        self.id = UUID()
        self.title = ekEvent.title ?? "Untitled"
        self.startDate = ekEvent.startDate ?? Date()
        self.endDate = ekEvent.endDate ?? Date().addingTimeInterval(3600)
        self.location = ekEvent.location
        self.notes = ekEvent.notes
        self.isAllDay = ekEvent.isAllDay
        self.calendarIdentifier = ekEvent.calendar?.calendarIdentifier
        self.colorHex = ekEvent.calendar?.cgColor.map { Color($0) }?.toHex() ?? "#4A90E2"
        self.source = .local
        self.attendees = ekEvent.attendees?.compactMap { participant in
            Attendee(
                id: UUID(),
                name: participant.name ?? "",
                email: participant.url.absoluteString.replacingOccurrences(of: "mailto:", with: ""),
                status: {
                    switch participant.participantStatus {
                    case .accepted: return .accepted
                    case .declined: return .declined
                    case .tentative: return .tentative
                    default: return .pending
                    }
                }()
            )
        } ?? []
        self.ekEventIdentifier = ekEvent.eventIdentifier
    }
}
