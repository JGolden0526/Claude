import SwiftUI

// MARK: - SettingsView

struct SettingsView: View {
    @EnvironmentObject var authService: AuthService
    @State private var showGmailConnect = false
    @State private var showOutlookConnect = false
    @State private var connectError: String?
    @State private var isConnecting = false
    @AppStorage("chrono.haptics") private var hapticsEnabled = true
    @AppStorage("chrono.defaultDuration") private var defaultEventDuration = 60
    @AppStorage("chrono.defaultReminder") private var defaultReminderOffset = 15
    @AppStorage("chrono.weekStart") private var weekStartsSunday = true
    @AppStorage("chrono.use24Hour") private var use24Hour = false

    var body: some View {
        NavigationStack {
            Form {
                // Connected Accounts
                Section {
                    ForEach(EmailProvider.allCases, id: \.self) { provider in
                        AccountRow(provider: provider)
                    }
                } header: {
                    Text("Connected Accounts")
                } footer: {
                    Text("Connect your Google or Microsoft account to sync calendar events and tasks.")
                }

                // Calendar Preferences
                Section {
                    Picker("Default Event Duration", selection: $defaultEventDuration) {
                        Text("30 minutes").tag(30)
                        Text("1 hour").tag(60)
                        Text("1.5 hours").tag(90)
                        Text("2 hours").tag(120)
                    }

                    Toggle("Week Starts on Sunday", isOn: $weekStartsSunday)
                    Toggle("Use 24-Hour Time", isOn: $use24Hour)
                } header: {
                    Text("Calendar")
                }

                // Reminders
                Section {
                    Picker("Default Reminder", selection: $defaultReminderOffset) {
                        Text("At time of event").tag(0)
                        Text("5 minutes before").tag(5)
                        Text("15 minutes before").tag(15)
                        Text("30 minutes before").tag(30)
                        Text("1 hour before").tag(60)
                        Text("1 day before").tag(1440)
                    }
                } header: {
                    Text("Reminders")
                }

                // App Settings
                Section {
                    Toggle("Haptic Feedback", isOn: $hapticsEnabled)
                } header: {
                    Text("App")}

                // About
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    Link("Privacy Policy", destination: URL(string: "https://chronoapp.example.com/privacy")!)
                    Link("Terms of Service", destination: URL(string: "https://chronoapp.example.com/terms")!)
                    Button("Clear Recent NL Inputs") {
                        // Accessed via NLViewModel
                    }
                    .foregroundColor(.red)
                } header: {
                    Text("About")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

// MARK: - AccountRow

struct AccountRow: View {
    @EnvironmentObject var authService: AuthService
    let provider: EmailProvider
    @State private var isConnecting = false
    @State private var showError: String?
    @State private var showDisconnectConfirm = false

    var connectedAccount: EmailAccount? {
        authService.connectedAccounts.first { $0.provider == provider }
    }

    var isConnected: Bool { connectedAccount?.isConnected ?? false }

    var body: some View {
        HStack(spacing: 14) {
            // Provider icon
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(provider.color.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: provider.brandIcon)
                    .font(.title3)
                    .foregroundColor(provider.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(provider.displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)

                if let account = connectedAccount, isConnected {
                    Text(account.email)
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("Not connected")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if isConnecting {
                ProgressView()
                    .scaleEffect(0.8)
            } else if isConnected {
                Button {
                    showDisconnectConfirm = true
                } label: {
                    Text("Connected")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.appSuccess)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.appSuccess.opacity(0.15))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    connect()
                } label: {
                    Text("Connect")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(provider.color)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .confirmationDialog(
            "Disconnect \(provider.displayName)?",
            isPresented: $showDisconnectConfirm,
            titleVisibility: .visible
        ) {
            Button("Disconnect", role: .destructive) {
                if let account = connectedAccount {
                    authService.disconnect(account: account)
                }
            }
        }
        .alert("Connection Error", isPresented: Binding(get: { showError != nil }, set: { if !$0 { showError = nil } })) {
            Button("OK") {}
        } message: {
            Text(showError ?? "")
        }
    }

    private func connect() {
        isConnecting = true
        Task {
            do {
                try await authService.connect(provider: provider)
            } catch {
                showError = error.localizedDescription
            }
            isConnecting = false
        }
    }
}

// MARK: - EmailIntegrationDetailView

struct EmailIntegrationDetailView: View {
    @EnvironmentObject var authService: AuthService
    let account: EmailAccount

    var body: some View {
        Form {
            Section {
                HStack {
                    Text("Account")
                    Spacer()
                    Text(account.email)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Provider")
                    Spacer()
                    Text(account.provider.displayName)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Status")
                    Spacer()
                    HStack(spacing: 4) {
                        Circle()
                            .fill(account.isConnected ? Color.appSuccess : .red)
                            .frame(width: 8, height: 8)
                        Text(account.isConnected ? "Connected" : "Disconnected")
                            .foregroundColor(account.isConnected ? .appSuccess : .red)
                    }
                }
                if let lastSync = account.lastSyncDate {
                    HStack {
                        Text("Last Sync")
                        Spacer()
                        Text(lastSync.relativeDateString)
                            .foregroundColor(.secondary)
                    }
                }
            } header: {
                Text("Account Info")
            }

            Section {
                let binding = Binding<Bool>(
                    get: { account.syncCalendar },
                    set: { _ in /* Update account */ }
                )
                Toggle("Sync Calendar", isOn: binding)
                Toggle("Sync Tasks", isOn: Binding(
                    get: { account.syncTasks },
                    set: { _ in }
                ))
            } header: {
                Text("Sync Options")
            }

            Section {
                Button("Disconnect Account", role: .destructive) {
                    authService.disconnect(account: account)
                }
            }
        }
        .navigationTitle(account.provider.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}
