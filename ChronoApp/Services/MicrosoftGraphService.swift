import Foundation

// MARK: - MicrosoftGraphService

/// Integration with Microsoft Graph API for Outlook Calendar and Microsoft To Do.
/// Uses REST API directly with OAuth2 tokens from AuthService.
final class MicrosoftGraphService {

    static let shared = MicrosoftGraphService()
    private let authService = AuthService.shared
    private let baseURL = "https://graph.microsoft.com/v1.0"

    private init() {}

    // MARK: - Outlook Calendar Events

    @MainActor
    func fetchEvents(from startDate: Date, to endDate: Date) async throws -> [CalendarEvent] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        let startStr = formatter.string(from: startDate)
        let endStr = formatter.string(from: endDate)

        var components = URLComponents(string: "\(baseURL)/me/calendarview")!
        components.queryItems = [
            URLQueryItem(name: "startDateTime", value: startStr),
            URLQueryItem(name: "endDateTime", value: endStr),
            URLQueryItem(name: "$select", value: "id,subject,body,start,end,location,isAllDay,attendees,webLink,importance"),
            URLQueryItem(name: "$orderby", value: "start/dateTime"),
            URLQueryItem(name: "$top", value: "250")
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("UTC", forHTTPHeaderField: "Prefer")

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(MSEventListResponse.self, from: data)
        return response.value.compactMap { CalendarEvent(from: $0) }
    }

    @MainActor
    func createEvent(_ event: CalendarEvent) async throws -> String {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/me/events")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let msEvent = MSEventCreate(from: event)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(msEvent)

        let (data, _) = try await URLSession.shared.data(for: request)
        let created = try JSONDecoder().decode(MSEventItem.self, from: data)
        return created.id
    }

    @MainActor
    func deleteEvent(eventID: String) async throws {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/me/events/\(eventID)")!
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (_, _) = try await URLSession.shared.data(for: request)
    }

    // MARK: - Microsoft To Do Tasks

    @MainActor
    func fetchTaskLists() async throws -> [MSTodoList] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/me/todo/lists")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(MSTodoListResponse.self, from: data)
        return response.value
    }

    @MainActor
    func fetchTasks(listID: String = "Tasks") async throws -> [AppTask] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/me/todo/lists/\(listID)/tasks?$top=200")!
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(MSTodoTaskListResponse.self, from: data)
        return response.value.map { AppTask(from: $0) }
    }

    @MainActor
    func createTask(_ task: AppTask, listID: String = "Tasks") async throws -> String {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        let url = URL(string: "\(baseURL)/me/todo/lists/\(listID)/tasks")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let msTask = MSTodoTaskCreate(from: task)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(msTask)

        let (data, _) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let created = try decoder.decode(MSTodoTask.self, from: data)
        return created.id
    }

    // MARK: - Email Events (Read-only for context)

    @MainActor
    func fetchRecentEmails() async throws -> [EmailMessage] {
        guard let account = authService.connectedAccounts.first(where: { $0.provider == .microsoft }) else {
            throw ServiceError.notConnected
        }

        let token = try await authService.validToken(for: account)
        var components = URLComponents(string: "\(baseURL)/me/messages")!
        components.queryItems = [
            URLQueryItem(name: "$select", value: "id,subject,from,receivedDateTime,bodyPreview,isRead"),
            URLQueryItem(name: "$top", value: "20"),
            URLQueryItem(name: "$orderby", value: "receivedDateTime desc")
        ]

        var request = URLRequest(url: components.url!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, _) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(MSEmailListResponse.self, from: data)
        return response.value.map { EmailMessage(from: $0) }
    }
}

// MARK: - MS Event Models

private struct MSEventListResponse: Decodable {
    let value: [MSEventItem]
}

struct MSEventItem: Decodable {
    let id: String
    let subject: String?
    let body: MSBody?
    let start: MSDateTime?
    let end: MSDateTime?
    let location: MSLocation?
    let isAllDay: Bool?
    let webLink: String?
    let importance: String?
    let attendees: [MSAttendee]?
}

private struct MSBody: Decodable {
    let content: String?
    let contentType: String?
}

struct MSDateTime: Decodable {
    let dateTime: String?
    let timeZone: String?

    var date: Date? {
        guard let dt = dateTime else { return nil }
        let formatters = [
            ISO8601DateFormatter(),
            { () -> DateFormatter in
                let f = DateFormatter()
                f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSS"
                return f
            }()
        ]
        for formatter in formatters {
            if let f = formatter as? ISO8601DateFormatter, let d = f.date(from: dt) { return d }
            if let f = formatter as? DateFormatter, let d = f.date(from: dt) { return d }
        }
        return nil
    }
}

private struct MSLocation: Decodable {
    let displayName: String?
}

private struct MSAttendee: Decodable {
    let emailAddress: MSEmailAddress?
    let status: MSResponseStatus?
}

private struct MSEmailAddress: Decodable {
    let name: String?
    let address: String?
}

private struct MSResponseStatus: Decodable {
    let response: String?
}

private struct MSEventCreate: Encodable {
    let subject: String
    let body: MSBodyEncoded?
    let start: MSDateTimeEncoded
    let end: MSDateTimeEncoded
    let location: MSLocationEncoded?
    let isAllDay: Bool

    init(from event: CalendarEvent) {
        self.subject = event.title
        self.body = event.notes.map { MSBodyEncoded(contentType: "text", content: $0) }
        self.start = MSDateTimeEncoded(date: event.startDate)
        self.end = MSDateTimeEncoded(date: event.endDate)
        self.location = event.location.map { MSLocationEncoded(displayName: $0) }
        self.isAllDay = event.isAllDay
    }
}

private struct MSBodyEncoded: Encodable {
    let contentType: String
    let content: String
}

private struct MSDateTimeEncoded: Encodable {
    let dateTime: String
    let timeZone: String

    init(date: Date) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        self.dateTime = formatter.string(from: date)
        self.timeZone = TimeZone.current.identifier
    }
}

private struct MSLocationEncoded: Encodable {
    let displayName: String
}

// MARK: - CalendarEvent from MS

extension CalendarEvent {
    init?(from msEvent: MSEventItem) {
        guard let startDate = msEvent.start?.date else { return nil }
        let endDate = msEvent.end?.date ?? startDate.addingTimeInterval(3600)

        self.id = UUID()
        self.title = msEvent.subject ?? "Untitled"
        self.startDate = startDate
        self.endDate = endDate
        self.location = msEvent.location?.displayName
        self.notes = msEvent.body?.content
        self.isAllDay = msEvent.isAllDay ?? false
        self.colorHex = "#0078D4"
        self.source = .microsoft
        self.calendarIdentifier = msEvent.id
        self.ekEventIdentifier = nil
        self.recurrenceRule = nil
        self.url = msEvent.webLink.flatMap { URL(string: $0) }
        self.attendees = msEvent.attendees?.compactMap { att in
            Attendee(
                id: UUID(),
                name: att.emailAddress?.name ?? "",
                email: att.emailAddress?.address ?? "",
                status: {
                    switch att.status?.response {
                    case "accepted": return .accepted
                    case "declined": return .declined
                    case "tentativelyAccepted": return .tentative
                    default: return .pending
                    }
                }()
            )
        } ?? []
    }
}

// MARK: - MS To Do Models

struct MSTodoList: Decodable, Identifiable {
    let id: String
    let displayName: String?
    let isOwner: Bool?
    let isShared: Bool?
}

private struct MSTodoListResponse: Decodable {
    let value: [MSTodoList]
}

private struct MSTodoTaskListResponse: Decodable {
    let value: [MSTodoTask]
}

struct MSTodoTask: Decodable {
    let id: String
    let title: String?
    let body: MSBody?
    let dueDateTime: MSDateTimeValue?
    let status: String?
    let importance: String?
    let isReminderOn: Bool?
    let reminderDateTime: MSDateTimeValue?
}

private struct MSBody: Decodable {
    let content: String?
}

private struct MSDateTimeValue: Decodable {
    let dateTime: String?
    let timeZone: String?

    var date: Date? {
        guard let dt = dateTime else { return nil }
        return ISO8601DateFormatter().date(from: dt)
    }
}

private struct MSTodoTaskCreate: Encodable {
    let title: String
    let body: MSBodyCreate?
    let dueDateTime: MSDateTimeCreate?
    let importance: String

    init(from task: AppTask) {
        self.title = task.title
        self.body = task.notes.map { MSBodyCreate(contentType: "text", content: $0) }
        self.dueDateTime = task.dueDate.map { MSDateTimeCreate(date: $0) }
        self.importance = task.priority == .high ? "high" :
                          task.priority == .medium ? "normal" : "low"
    }
}

private struct MSBodyCreate: Encodable {
    let contentType: String
    let content: String
}

private struct MSDateTimeCreate: Encodable {
    let dateTime: String
    let timeZone: String

    init(date: Date) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        self.dateTime = formatter.string(from: date)
        self.timeZone = TimeZone.current.identifier
    }
}

extension AppTask {
    init(from msTask: MSTodoTask) {
        self.id = UUID()
        self.title = msTask.title ?? "Untitled"
        self.notes = msTask.body?.content
        self.isCompleted = msTask.status == "completed"
        self.dueDate = msTask.dueDateTime?.date
        self.priority = {
            switch msTask.importance {
            case "high": return .high
            case "normal": return .medium
            default: return .low
            }
        }()
        self.subtasks = []
        self.tags = []
        self.listName = "Microsoft To Do"
        self.source = .microsoft
        self.attachmentURLs = []
    }
}

// MARK: - Email Message

struct EmailMessage: Identifiable {
    let id: String
    let subject: String
    let from: String
    let receivedDate: Date
    let preview: String
    let isRead: Bool
}

private struct MSEmailListResponse: Decodable {
    let value: [MSEmail]
}

private struct MSEmail: Decodable {
    let id: String
    let subject: String?
    let from: MSEmailFrom?
    let receivedDateTime: Date?
    let bodyPreview: String?
    let isRead: Bool?
}

private struct MSEmailFrom: Decodable {
    let emailAddress: MSEmailAddress2?
}

private struct MSEmailAddress2: Decodable {
    let name: String?
    let address: String?
}

extension EmailMessage {
    init(from msEmail: MSEmail) {
        self.id = msEmail.id
        self.subject = msEmail.subject ?? "(No Subject)"
        self.from = msEmail.from?.emailAddress?.name ?? msEmail.from?.emailAddress?.address ?? ""
        self.receivedDate = msEmail.receivedDateTime ?? Date()
        self.preview = msEmail.bodyPreview ?? ""
        self.isRead = msEmail.isRead ?? true
    }
}
