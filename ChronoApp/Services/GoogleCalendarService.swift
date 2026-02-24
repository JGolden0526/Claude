import Foundation

// MARK: - GoogleCalendarService

/// Integration with Google Calendar and Google Tasks APIs.
/// Uses REST API directly (no SDK dependency) with OAuth2 tokens from AuthService.
final class GoogleCalendarService {

    static let shared = GoogleCalendarService()
    private let authService = AuthService.shared
    private let baseURL = "https://www.googleapis.com/calendar/v3"
    private let tasksBaseURL = "https://www.googleapis.com/tasks/v1"

    private init() {}

    // MARK: - Calendar Events

    @MainActor
    func fetchEvents(from startDate: Date, to endDate: Date) async throws -> [CalendarEvent] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let timeMin = ISO8601DateFormatter().string(from: startDate)
        let timeMax = ISO8601DateFormatter().string(from: endDate)

        var components = URLComponents(string: "\(baseURL)/calendars/primary/events")!
        components.queryItems = [
            URLQueryItem(name: "timeMin", value: timeMin),
            URLQueryItem(name: "timeMax", value: timeMax),
            URLQueryItem(name: "singleEvents", value: "true"),
            URLQueryItem(name: "orderBy", value: "startTime"),
            URLQueryItem(name: "maxResults", value: "250")
        ]

        let request = authorizedRequest(url: components.url!, token: token)
        let (data, _) = try await URLSession.shared.data(for: request)

        let response = try JSONDecoder().decode(GoogleEventListResponse.self, from: data)
        return response.items.compactMap { CalendarEvent(from: $0) }
    }

    @MainActor
    func createEvent(_ event: CalendarEvent) async throws -> String {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/calendars/primary/events")!
        var request = authorizedRequest(url: url, token: token, method: "POST")

        let googleEvent = GoogleEventCreate(from: event)
        request.httpBody = try JSONEncoder().encode(googleEvent)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 ||
              (response as? HTTPURLResponse)?.statusCode == 201 else {
            throw ServiceError.requestFailed
        }

        let created = try JSONDecoder().decode(GoogleEventItem.self, from: data)
        return created.id
    }

    @MainActor
    func updateEvent(_ event: CalendarEvent, eventID: String) async throws {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/calendars/primary/events/\(eventID)")!
        var request = authorizedRequest(url: url, token: token, method: "PUT")

        let googleEvent = GoogleEventCreate(from: event)
        request.httpBody = try JSONEncoder().encode(googleEvent)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (_, _) = try await URLSession.shared.data(for: request)
    }

    @MainActor
    func deleteEvent(eventID: String) async throws {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/calendars/primary/events/\(eventID)")!
        let request = authorizedRequest(url: url, token: token, method: "DELETE")
        let (_, _) = try await URLSession.shared.data(for: request)
    }

    // MARK: - Google Tasks

    @MainActor
    func fetchTasks() async throws -> [AppTask] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(tasksBaseURL)/lists/@default/tasks?maxResults=100&showCompleted=false")!
        let request = authorizedRequest(url: url, token: token)
        let (data, _) = try await URLSession.shared.data(for: request)

        let response = try JSONDecoder().decode(GoogleTaskListResponse.self, from: data)
        return response.items.map { AppTask(from: $0) }
    }

    @MainActor
    func createTask(_ task: AppTask) async throws -> String {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .google }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(tasksBaseURL)/lists/@default/tasks")!
        var request = authorizedRequest(url: url, token: token, method: "POST")

        let googleTask = GoogleTaskCreate(from: task)
        request.httpBody = try JSONEncoder().encode(googleTask)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, _) = try await URLSession.shared.data(for: request)
        let created = try JSONDecoder().decode(GoogleTaskItem.self, from: data)
        return created.id
    }

    // MARK: - Helpers

    private func authorizedRequest(url: URL, token: String, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }
}

// MARK: - Google API Response Models

private struct GoogleEventListResponse: Decodable {
    let items: [GoogleEventItem]
}

struct GoogleEventItem: Decodable {
    let id: String
    let summary: String?
    let description: String?
    let location: String?
    let start: GoogleDateTime?
    let end: GoogleDateTime?
    let colorId: String?
    let htmlLink: String?
    let attendees: [GoogleAttendee]?
}

struct GoogleDateTime: Decodable {
    let dateTime: String?
    let date: String?
    let timeZone: String?

    var date_: Date? {
        if let dt = dateTime {
            return ISO8601DateFormatter().date(from: dt)
        }
        if let d = date {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.date(from: d)
        }
        return nil
    }
}

struct GoogleAttendee: Decodable {
    let email: String?
    let displayName: String?
    let responseStatus: String?
}

private struct GoogleEventCreate: Encodable {
    let summary: String
    let description: String?
    let location: String?
    let start: GoogleDateTimeEncoded
    let end: GoogleDateTimeEncoded

    init(from event: CalendarEvent) {
        self.summary = event.title
        self.description = event.notes
        self.location = event.location
        self.start = GoogleDateTimeEncoded(date: event.startDate, isAllDay: event.isAllDay)
        self.end = GoogleDateTimeEncoded(date: event.endDate, isAllDay: event.isAllDay)
    }
}

private struct GoogleDateTimeEncoded: Encodable {
    let dateTime: String?
    let date: String?
    let timeZone: String?

    init(date: Date, isAllDay: Bool) {
        if isAllDay {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd"
            self.date = formatter.string(from: date)
            self.dateTime = nil
            self.timeZone = nil
        } else {
            self.dateTime = ISO8601DateFormatter().string(from: date)
            self.date = nil
            self.timeZone = TimeZone.current.identifier
        }
    }
}

// MARK: - CalendarEvent from Google

extension CalendarEvent {
    init?(from googleEvent: GoogleEventItem) {
        guard let startDate = googleEvent.start?.date_ else { return nil }
        let endDate = googleEvent.end?.date_ ?? startDate.addingTimeInterval(3600)

        self.id = UUID()
        self.title = googleEvent.summary ?? "Untitled"
        self.startDate = startDate
        self.endDate = endDate
        self.location = googleEvent.location
        self.notes = googleEvent.description
        self.isAllDay = googleEvent.start?.dateTime == nil
        self.colorHex = Self.googleColorHex(colorId: googleEvent.colorId)
        self.source = .google
        self.calendarIdentifier = googleEvent.id
        self.ekEventIdentifier = nil
        self.recurrenceRule = nil
        self.url = googleEvent.htmlLink.flatMap { URL(string: $0) }
        self.attendees = googleEvent.attendees?.compactMap { attendee in
            Attendee(
                id: UUID(),
                name: attendee.displayName ?? attendee.email ?? "",
                email: attendee.email ?? "",
                status: {
                    switch attendee.responseStatus {
                    case "accepted": return .accepted
                    case "declined": return .declined
                    case "tentative": return .tentative
                    default: return .pending
                    }
                }()
            )
        } ?? []
    }

    private static func googleColorHex(colorId: String?) -> String {
        let colorMap: [String: String] = [
            "1": "#A4BDFC", "2": "#7AE7BF", "3": "#DBADFF", "4": "#FF887C",
            "5": "#FBD75B", "6": "#FFB878", "7": "#46D6DB", "8": "#E1E1E1",
            "9": "#5484ED", "10": "#51B749", "11": "#DC2127"
        ]
        return colorMap[colorId ?? ""] ?? "#4A90E2"
    }
}

// MARK: - Google Tasks

private struct GoogleTaskListResponse: Decodable {
    let items: [GoogleTaskItem]
}

struct GoogleTaskItem: Decodable {
    let id: String
    let title: String?
    let notes: String?
    let due: String?
    let status: String?
    let links: [GoogleTaskLink]?
}

private struct GoogleTaskLink: Decodable {
    let type: String?
    let link: String?
}

private struct GoogleTaskCreate: Encodable {
    let title: String
    let notes: String?
    let due: String?

    init(from task: AppTask) {
        self.title = task.title
        self.notes = task.notes
        if let due = task.dueDate {
            self.due = ISO8601DateFormatter().string(from: due)
        } else {
            self.due = nil
        }
    }
}

extension AppTask {
    init(from googleTask: GoogleTaskItem) {
        self.id = UUID()
        self.title = googleTask.title ?? "Untitled"
        self.notes = googleTask.notes
        self.isCompleted = googleTask.status == "completed"
        self.priority = .none
        self.subtasks = []
        self.tags = []
        self.listName = "Google Tasks"
        self.source = .google
        self.attachmentURLs = []

        if let due = googleTask.due {
            self.dueDate = ISO8601DateFormatter().date(from: due)
        }
    }
}

// MARK: - ServiceError

enum ServiceError: LocalizedError {
    case notConnected
    case requestFailed
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .notConnected: return "Account not connected. Please connect in Settings."
        case .requestFailed: return "Request to server failed."
        case .decodingFailed: return "Failed to parse server response."
        }
    }
}
