import Foundation
import SwiftUI

// MARK: - EmailAccount

struct EmailAccount: Identifiable, Codable {
    let id: UUID
    var provider: EmailProvider
    var displayName: String
    var email: String
    var isConnected: Bool
    /// In memory only. Persisted to the Keychain by `AccountStorage`, never encoded.
    var accessToken: String?
    /// In memory only. Persisted to the Keychain by `AccountStorage`, never encoded.
    var refreshToken: String?
    var tokenExpiry: Date?
    var syncCalendar: Bool
    var syncTasks: Bool
    var lastSyncDate: Date?

    /// Tokens are deliberately excluded so they never reach UserDefaults or backups.
    private enum CodingKeys: String, CodingKey {
        case id, provider, displayName, email, isConnected
        case tokenExpiry, syncCalendar, syncTasks, lastSyncDate
    }

    init(
        id: UUID = UUID(),
        provider: EmailProvider,
        displayName: String = "",
        email: String = "",
        isConnected: Bool = false,
        syncCalendar: Bool = true,
        syncTasks: Bool = true
    ) {
        self.id = id
        self.provider = provider
        self.displayName = displayName
        self.email = email
        self.isConnected = isConnected
        self.syncCalendar = syncCalendar
        self.syncTasks = syncTasks
    }

    var isTokenValid: Bool {
        guard let expiry = tokenExpiry, let _ = accessToken else { return false }
        return expiry > Date()
    }
}

// MARK: - EmailProvider

enum EmailProvider: String, Codable, CaseIterable {
    case google = "Google"
    case microsoft = "Microsoft"

    var icon: String {
        switch self {
        case .google: return "google_icon"
        case .microsoft: return "microsoft_icon"
        }
    }

    var color: Color {
        switch self {
        case .google: return Color(hex: "#EA4335") ?? .red
        case .microsoft: return Color(hex: "#0078D4") ?? .blue
        }
    }

    var displayName: String {
        switch self {
        case .google: return "Google / Gmail"
        case .microsoft: return "Microsoft / Outlook"
        }
    }

    var brandIcon: String {
        switch self {
        case .google: return "g.circle.fill"
        case .microsoft: return "m.circle.fill"
        }
    }

    // OAuth endpoints
    var authorizationURL: String {
        switch self {
        case .google:
            return "https://accounts.google.com/o/oauth2/v2/auth"
        case .microsoft:
            return "https://login.microsoftonline.com/common/oauth2/v2.0/authorize"
        }
    }

    var tokenURL: String {
        switch self {
        case .google:
            return "https://oauth2.googleapis.com/token"
        case .microsoft:
            return "https://login.microsoftonline.com/common/oauth2/v2.0/token"
        }
    }

    var scopes: [String] {
        switch self {
        case .google:
            return [
                "https://www.googleapis.com/auth/calendar",
                "https://www.googleapis.com/auth/tasks",
                "https://www.googleapis.com/auth/gmail.readonly",
                "email",
                "profile"
            ]
        case .microsoft:
            return [
                "openid",
                "email",
                "profile",
                "Calendars.ReadWrite",
                "Tasks.ReadWrite",
                "Mail.Read",
                "offline_access"
            ]
        }
    }

    var calendarAPIBase: String {
        switch self {
        case .google: return "https://www.googleapis.com/calendar/v3"
        case .microsoft: return "https://graph.microsoft.com/v1.0"
        }
    }
}
