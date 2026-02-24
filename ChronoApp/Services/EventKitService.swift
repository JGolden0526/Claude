import Foundation
import EventKit
import Combine

// MARK: - EventKitService

/// Bridges ChronoApp with the device's native Calendar and Reminders via EventKit.
@MainActor
final class EventKitService: ObservableObject {

    static let shared = EventKitService()

    private let store = EKEventStore()

    @Published var authorizationStatus: EKAuthorizationStatus = .notDetermined
    @Published var remindersAuthorizationStatus: EKAuthorizationStatus = .notDetermined
    @Published var isCalendarAuthorized = false
    @Published var isRemindersAuthorized = false

    private init() {
        updateAuthorizationStatus()
    }

    // MARK: - Authorization

    func updateAuthorizationStatus() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        remindersAuthorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
        isCalendarAuthorized = authorizationStatus == .fullAccess || authorizationStatus == .writeOnly
        isRemindersAuthorized = remindersAuthorizationStatus == .fullAccess
    }

    func requestCalendarAccess() async -> Bool {
        do {
            if #available(iOS 17.0, *) {
                let granted = try await store.requestFullAccessToEvents()
                isCalendarAuthorized = granted
                return granted
            } else {
                return await withCheckedContinuation { continuation in
                    store.requestAccess(to: .event) { [weak self] granted, _ in
                        Task { @MainActor in
                            self?.isCalendarAuthorized = granted
                        }
                        continuation.resume(returning: granted)
                    }
                }
            }
        } catch {
            return false
        }
    }

    func requestRemindersAccess() async -> Bool {
        do {
            if #available(iOS 17.0, *) {
                let granted = try await store.requestFullAccessToReminders()
                isRemindersAuthorized = granted
                return granted
            } else {
                return await withCheckedContinuation { continuation in
                    store.requestAccess(to: .reminder) { [weak self] granted, _ in
                        Task { @MainActor in
                            self?.isRemindersAuthorized = granted
                        }
                        continuation.resume(returning: granted)
                    }
                }
            }
        } catch {
            return false
        }
    }

    // MARK: - Calendar Events

    func fetchEvents(from startDate: Date, to endDate: Date) -> [CalendarEvent] {
        guard isCalendarAuthorized else { return [] }
        let predicate = store.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
        let ekEvents = store.events(matching: predicate)
        return ekEvents.map { CalendarEvent(from: $0) }
    }

    func saveEvent(_ event: CalendarEvent) throws -> String {
        guard isCalendarAuthorized else { throw EventKitError.notAuthorized }

        let ekEvent: EKEvent
        if let identifier = event.ekEventIdentifier,
           let existing = store.event(withIdentifier: identifier) {
            ekEvent = existing
        } else {
            ekEvent = EKEvent(eventStore: store)
            ekEvent.calendar = store.defaultCalendarForNewEvents
        }

        ekEvent.title = event.title
        ekEvent.startDate = event.startDate
        ekEvent.endDate = event.endDate
        ekEvent.isAllDay = event.isAllDay
        ekEvent.location = event.location
        ekEvent.notes = event.notes
        ekEvent.url = event.url

        if let recurrence = event.recurrenceRule {
            let rule = EKRecurrenceRule(
                recurrenceWith: ekFrequency(from: recurrence.frequency),
                interval: recurrence.interval,
                end: recurrence.endDate.map { EKRecurrenceEnd(end: $0) }
            )
            ekEvent.recurrenceRules = [rule]
        }

        try store.save(ekEvent, span: .thisEvent)
        return ekEvent.eventIdentifier
    }

    func deleteEvent(identifier: String) throws {
        guard isCalendarAuthorized else { throw EventKitError.notAuthorized }
        if let event = store.event(withIdentifier: identifier) {
            try store.remove(event, span: .thisEvent)
        }
    }

    func fetchCalendars() -> [EKCalendar] {
        store.calendars(for: .event)
    }

    // MARK: - Reminders

    func fetchReminders() async -> [AppReminder] {
        guard isRemindersAuthorized else { return [] }
        return await withCheckedContinuation { continuation in
            let predicate = store.predicateForReminders(in: nil)
            store.fetchReminders(matching: predicate) { ekReminders in
                let reminders = (ekReminders ?? []).map { AppReminder(from: $0) }
                continuation.resume(returning: reminders)
            }
        }
    }

    func saveReminder(_ reminder: AppReminder) throws {
        guard isRemindersAuthorized else { throw EventKitError.notAuthorized }

        let ekReminder: EKReminder
        if let identifier = reminder.ekReminderIdentifier,
           let existing = store.calendarItem(withIdentifier: identifier) as? EKReminder {
            ekReminder = existing
        } else {
            ekReminder = EKReminder(eventStore: store)
            ekReminder.calendar = store.defaultCalendarForNewReminders()
        }

        ekReminder.title = reminder.title
        ekReminder.notes = reminder.notes
        ekReminder.isCompleted = reminder.isCompleted
        ekReminder.priority = reminder.priority.rawValue
        ekReminder.url = reminder.url

        if let dueDate = reminder.dueDate {
            ekReminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dueDate
            )
        }

        for alert in reminder.alerts {
            if let triggerDate = alert.triggerDate {
                let ekAlarm = EKAlarm(absoluteDate: triggerDate)
                ekReminder.addAlarm(ekAlarm)
            }
        }

        try store.save(ekReminder, commit: true)
    }

    func deleteReminder(identifier: String) throws {
        guard isRemindersAuthorized else { throw EventKitError.notAuthorized }
        if let reminder = store.calendarItem(withIdentifier: identifier) as? EKReminder {
            try store.remove(reminder, commit: true)
        }
    }

    // MARK: - Helpers

    private func ekFrequency(from frequency: RecurrenceRule.RecurrenceFrequency) -> EKRecurrenceFrequency {
        switch frequency {
        case .daily: return .daily
        case .weekly, .biweekly: return .weekly
        case .monthly: return .monthly
        case .yearly: return .yearly
        }
    }
}

// MARK: - EventKitError

enum EventKitError: LocalizedError {
    case notAuthorized
    case saveFailed(Error)
    case deleteFailed(Error)

    var errorDescription: String? {
        switch self {
        case .notAuthorized: return "Calendar access not authorized. Please enable in Settings."
        case .saveFailed(let e): return "Failed to save: \(e.localizedDescription)"
        case .deleteFailed(let e): return "Failed to delete: \(e.localizedDescription)"
        }
    }
}
