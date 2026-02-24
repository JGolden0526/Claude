import Foundation
import SwiftUI
import Combine
import EventKit

// MARK: - CalendarViewModel

@MainActor
final class CalendarViewModel: ObservableObject {

    // MARK: - Published State

    @Published var selectedDate: Date = Date()
    @Published var displayedMonth: Date = Date()
    @Published var events: [CalendarEvent] = []
    @Published var selectedEvent: CalendarEvent?
    @Published var isLoading = false
    @Published var error: String?
    @Published var calendarViewMode: CalendarViewMode = .month
    @Published var showAddEvent = false
    @Published var showEventDetail = false

    // MARK: - Dependencies

    private let eventKitService = EventKitService.shared
    private let googleService = GoogleCalendarService.shared
    private let microsoftService = MicrosoftGraphService.shared
    let authService = AuthService.shared

    // MARK: - Computed Properties

    var eventsForSelectedDate: [CalendarEvent] {
        events.filter { event in
            event.startDate.isSameDay(as: selectedDate) ||
            (event.isAllDay && event.startDate <= selectedDate && event.endDate >= selectedDate)
        }.sorted { $0.startDate < $1.startDate }
    }

    var eventsForDisplayedMonth: [CalendarEvent] {
        events.filter { event in
            Calendar.current.isDate(event.startDate, equalTo: displayedMonth, toGranularity: .month)
        }
    }

    var eventsByDate: [Date: [CalendarEvent]] {
        Dictionary(grouping: events) { $0.startDate.startOfDay }
    }

    func events(for date: Date) -> [CalendarEvent] {
        events.filter { event in
            event.startDate.isSameDay(as: date) ||
            (event.isAllDay && event.startDate <= date && event.endDate >= date)
        }.sorted { $0.startDate < $1.startDate }
    }

    func hasEvents(on date: Date) -> Bool {
        !events(for: date).isEmpty
    }

    var upcomingEvents: [CalendarEvent] {
        events
            .filter { $0.startDate >= Date() }
            .sorted { $0.startDate < $1.startDate }
            .prefix(10)
            .map { $0 }
    }

    // MARK: - Data Loading

    func loadEvents() async {
        isLoading = true
        error = nil

        let startDate = displayedMonth.startOfMonth.adding(.month, value: -1)
        let endDate = displayedMonth.endOfMonth.adding(.month, value: 1)

        var allEvents: [CalendarEvent] = []

        // Local EventKit events
        if eventKitService.isCalendarAuthorized {
            let localEvents = eventKitService.fetchEvents(from: startDate, to: endDate)
            allEvents.append(contentsOf: localEvents)
        } else {
            let granted = await eventKitService.requestCalendarAccess()
            if granted {
                let localEvents = eventKitService.fetchEvents(from: startDate, to: endDate)
                allEvents.append(contentsOf: localEvents)
            }
        }

        // Google Calendar events
        if authService.connectedAccounts.contains(where: { $0.provider == .google && $0.isConnected && $0.syncCalendar }) {
            do {
                let googleEvents = try await googleService.fetchEvents(from: startDate, to: endDate)
                allEvents.append(contentsOf: googleEvents)
            } catch {
                self.error = "Google Calendar: \(error.localizedDescription)"
            }
        }

        // Microsoft Calendar events
        if authService.connectedAccounts.contains(where: { $0.provider == .microsoft && $0.isConnected && $0.syncCalendar }) {
            do {
                let msEvents = try await microsoftService.fetchEvents(from: startDate, to: endDate)
                allEvents.append(contentsOf: msEvents)
            } catch {
                self.error = "Outlook: \(error.localizedDescription)"
            }
        }

        events = allEvents.sorted { $0.startDate < $1.startDate }
        isLoading = false
    }

    // MARK: - CRUD Operations

    func saveEvent(_ event: CalendarEvent) async {
        do {
            switch event.source {
            case .local, .icloud:
                let id = try eventKitService.saveEvent(event)
                var saved = event
                saved.ekEventIdentifier = id
                updateEvent(saved)
            case .google:
                let id = try await googleService.createEvent(event)
                var saved = event
                saved.calendarIdentifier = id
                updateEvent(saved)
            case .microsoft:
                let id = try await microsoftService.createEvent(event)
                var saved = event
                saved.calendarIdentifier = id
                updateEvent(saved)
            }
            await loadEvents()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func deleteEvent(_ event: CalendarEvent) async {
        do {
            switch event.source {
            case .local, .icloud:
                if let id = event.ekEventIdentifier {
                    try eventKitService.deleteEvent(identifier: id)
                }
            case .google:
                if let id = event.calendarIdentifier {
                    try await googleService.deleteEvent(eventID: id)
                }
            case .microsoft:
                if let id = event.calendarIdentifier {
                    try await microsoftService.deleteEvent(eventID: id)
                }
            }
            events.removeAll { $0.id == event.id }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func updateEvent(_ event: CalendarEvent) {
        if let idx = events.firstIndex(where: { $0.id == event.id }) {
            events[idx] = event
        } else {
            events.append(event)
        }
    }

    // MARK: - Navigation

    func nextMonth() {
        displayedMonth = displayedMonth.adding(.month, value: 1)
        Task { await loadEvents() }
    }

    func previousMonth() {
        displayedMonth = displayedMonth.adding(.month, value: -1)
        Task { await loadEvents() }
    }

    func goToToday() {
        selectedDate = Date()
        displayedMonth = Date()
        Task { await loadEvents() }
    }

    func selectDate(_ date: Date) {
        selectedDate = date
        if !Calendar.current.isDate(date, equalTo: displayedMonth, toGranularity: .month) {
            displayedMonth = date
            Task { await loadEvents() }
        }
    }

    // MARK: - Quick Event Creation (from NL)

    func createEvent(from parseResult: NLParseResult) async {
        let event = CalendarEvent(
            title: parseResult.title,
            startDate: parseResult.date ?? Date(),
            endDate: parseResult.endDate ?? parseResult.date?.addingTimeInterval(3600) ?? Date().addingTimeInterval(3600),
            location: parseResult.location,
            notes: !parseResult.people.isEmpty ? "With: \(parseResult.people.joined(separator: ", "))" : nil,
            isAllDay: parseResult.duration.map { $0 >= 86400 } ?? false,
            colorHex: "#4A90E2",
            source: .local
        )
        await saveEvent(event)
    }
}

// MARK: - CalendarViewMode

enum CalendarViewMode: String, CaseIterable {
    case day = "Day"
    case week = "Week"
    case month = "Month"

    var icon: String {
        switch self {
        case .day: return "square"
        case .week: return "rectangle.split.3x1"
        case .month: return "calendar"
        }
    }
}
