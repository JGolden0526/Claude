import Foundation
import AuthenticationServices
import SwiftUI
import Combine

// MARK: - AuthService

/// Handles OAuth2 authentication flows for Google and Microsoft accounts
/// using ASWebAuthenticationSession (native iOS browser-based auth).
@MainActor
final class AuthService: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {

    static let shared = AuthService()

    @Published var connectedAccounts: [EmailAccount] = []

    // IMPORTANT: Replace these with your actual OAuth client IDs from:
    // Google: console.cloud.google.com
    // Microsoft: portal.azure.com
    private let googleClientID = "YOUR_GOOGLE_CLIENT_ID.apps.googleusercontent.com"
    private let microsoftClientID = "YOUR_MICROSOFT_CLIENT_ID"
    private let redirectURI = "com.chronoapp.oauth://oauth/callback"

    private let storage = AccountStorage()

    private override init() {
        super.init()
        connectedAccounts = storage.load()
    }

    // MARK: - Connect Account

    func connect(provider: EmailProvider) async throws {
        let authURL = buildAuthURL(for: provider)
        let callbackScheme = "com.chronoapp.oauth"

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: callbackScheme
            ) { url, error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else if let url = url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: AuthError.unknownError)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }

        // Extract authorization code
        guard let code = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw AuthError.noAuthCode
        }

        // Exchange code for tokens
        let tokenResponse = try await exchangeCode(code, for: provider)
        let userInfo = try await fetchUserInfo(accessToken: tokenResponse.accessToken, provider: provider)

        var account = EmailAccount(
            provider: provider,
            displayName: userInfo.name,
            email: userInfo.email,
            isConnected: true,
            syncCalendar: true,
            syncTasks: true
        )
        account.accessToken = tokenResponse.accessToken
        account.refreshToken = tokenResponse.refreshToken
        account.tokenExpiry = Date().addingTimeInterval(tokenResponse.expiresIn)

        // Remove existing account of same provider, including its stored tokens
        for old in connectedAccounts where old.provider == provider {
            storage.removeTokens(for: old.id)
        }
        connectedAccounts.removeAll { $0.provider == provider }
        connectedAccounts.append(account)
        storage.save(connectedAccounts)
    }

    func disconnect(account: EmailAccount) {
        connectedAccounts.removeAll { $0.id == account.id }
        storage.removeTokens(for: account.id)
        storage.save(connectedAccounts)
    }

    // MARK: - Token Management

    func validToken(for account: EmailAccount) async throws -> String {
        if account.isTokenValid, let token = account.accessToken {
            return token
        }
        return try await refreshToken(for: account)
    }

    private func refreshToken(for account: EmailAccount) async throws -> String {
        guard let refreshToken = account.refreshToken else {
            throw AuthError.noRefreshToken
        }

        var params: [String: String] = [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "redirect_uri": redirectURI
        ]

        switch account.provider {
        case .google:
            params["client_id"] = googleClientID
        case .microsoft:
            params["client_id"] = microsoftClientID
        }

        let tokenURL = URL(string: account.provider.tokenURL)!
        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = params.map { "\($0.key)=\($0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(TokenResponse.self, from: data)

        // Update stored account
        if let index = connectedAccounts.firstIndex(where: { $0.id == account.id }) {
            connectedAccounts[index].accessToken = response.accessToken
            connectedAccounts[index].tokenExpiry = Date().addingTimeInterval(response.expiresIn)
            if let newRefresh = response.refreshToken {
                connectedAccounts[index].refreshToken = newRefresh
            }
            storage.save(connectedAccounts)
        }

        return response.accessToken
    }

    // MARK: - OAuth URL Building

    private func buildAuthURL(for provider: EmailProvider) -> URL {
        var components = URLComponents(string: provider.authorizationURL)!
        let clientID = provider == .google ? googleClientID : microsoftClientID

        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: provider.scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: UUID().uuidString),
            URLQueryItem(name: "access_type", value: provider == .google ? "offline" : nil),
            URLQueryItem(name: "prompt", value: "consent")
        ].compactMap { $0.value != nil ? $0 : nil }

        return components.url!
    }

    // MARK: - Token Exchange

    private func exchangeCode(_ code: String, for provider: EmailProvider) async throws -> TokenResponse {
        var params: [String: String] = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": redirectURI
        ]

        switch provider {
        case .google:
            params["client_id"] = googleClientID
        case .microsoft:
            params["client_id"] = microsoftClientID
        }

        let tokenURL = URL(string: provider.tokenURL)!
        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw AuthError.tokenExchangeFailed
        }
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }

    // MARK: - User Info

    private func fetchUserInfo(accessToken: String, provider: EmailProvider) async throws -> UserInfo {
        let url: URL
        switch provider {
        case .google:
            url = URL(string: "https://www.googleapis.com/oauth2/v2/userinfo")!
        case .microsoft:
            url = URL(string: "https://graph.microsoft.com/v1.0/me")!
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let (data, _) = try await URLSession.shared.data(for: request)

        switch provider {
        case .google:
            struct GoogleUser: Decodable { let name: String; let email: String }
            let user = try JSONDecoder().decode(GoogleUser.self, from: data)
            return UserInfo(name: user.name, email: user.email)
        case .microsoft:
            struct MSUser: Decodable {
                let displayName: String?
                let mail: String?
                let userPrincipalName: String?
            }
            let user = try JSONDecoder().decode(MSUser.self, from: data)
            return UserInfo(
                name: user.displayName ?? "Microsoft User",
                email: user.mail ?? user.userPrincipalName ?? ""
            )
        }
    }

    // MARK: - ASWebAuthenticationPresentationContextProviding

    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}

// MARK: - Supporting Types

private struct TokenResponse: Decodable {
    let accessToken: String
    let refreshToken: String?
    let expiresIn: TimeInterval

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
    }
}

private struct UserInfo {
    let name: String
    let email: String
}

enum AuthError: LocalizedError {
    case unknownError
    case noAuthCode
    case tokenExchangeFailed
    case noRefreshToken

    var errorDescription: String? {
        switch self {
        case .unknownError: return "Authentication failed."
        case .noAuthCode: return "No authorization code received."
        case .tokenExchangeFailed: return "Failed to exchange authorization code for token."
        case .noRefreshToken: return "No refresh token available. Please reconnect your account."
        }
    }
}

// MARK: - AccountStorage

/// Persists account metadata to UserDefaults and OAuth tokens to the Keychain.
private class AccountStorage {
    private let key = "chrono.accounts"
    private let defaults = UserDefaults.standard
    private let keychain = KeychainStore(service: "com.chronoapp.oauth-tokens")

    private struct StoredTokens: Codable {
        var accessToken: String?
        var refreshToken: String?
    }

    /// Shape of accounts saved by builds that wrote tokens into UserDefaults.
    private struct LegacyAccount: Decodable {
        let id: UUID
        let accessToken: String?
        let refreshToken: String?
    }

    func save(_ accounts: [EmailAccount]) {
        for account in accounts {
            saveTokens(for: account)
        }
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        defaults.set(data, forKey: key)
    }

    func load() -> [EmailAccount] {
        guard let data = defaults.data(forKey: key) else {
            // No metadata means a fresh install. Keychain items survive app
            // deletion, so clear any tokens left by a previous install.
            try? keychain.removeAll()
            return []
        }
        guard var accounts = try? JSONDecoder().decode([EmailAccount].self, from: data) else {
            return []
        }

        let legacy = (try? JSONDecoder().decode([LegacyAccount].self, from: data)) ?? []
        let needsMigration = legacy.contains { $0.accessToken != nil || $0.refreshToken != nil }

        for index in accounts.indices {
            let id = accounts[index].id
            if let tokens = loadTokens(for: id) {
                accounts[index].accessToken = tokens.accessToken
                accounts[index].refreshToken = tokens.refreshToken
            } else if let old = legacy.first(where: { $0.id == id }) {
                accounts[index].accessToken = old.accessToken
                accounts[index].refreshToken = old.refreshToken
            }
        }

        if needsMigration {
            // Move tokens into the Keychain and rewrite UserDefaults without them.
            save(accounts)
        }
        return accounts
    }

    func removeTokens(for id: UUID) {
        try? keychain.remove(for: id.uuidString)
    }

    private func saveTokens(for account: EmailAccount) {
        let tokens = StoredTokens(accessToken: account.accessToken, refreshToken: account.refreshToken)
        guard tokens.accessToken != nil || tokens.refreshToken != nil else {
            removeTokens(for: account.id)
            return
        }
        guard let data = try? JSONEncoder().encode(tokens) else { return }
        do {
            try keychain.set(data, for: account.id.uuidString)
        } catch {
            assertionFailure("Failed to store tokens in Keychain: \(error)")
        }
    }

    private func loadTokens(for id: UUID) -> StoredTokens? {
        guard let data = try? keychain.data(for: id.uuidString) else { return nil }
        return try? JSONDecoder().decode(StoredTokens.self, from: data)
    }
}
