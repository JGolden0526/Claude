# ChronoApp - Calendar, Tasks & Reminders for iPhone & iPad

A native iOS/iPadOS app that unifies your calendar, task list, and reminders with **natural language input** and deep integration with **Gmail** and **Outlook**.

## Features

### Calendar
- Month, Week, and Day views
- Color-coded events with customizable palettes
- All-day event support
- Recurring events (daily, weekly, biweekly, monthly, yearly)
- Attendee management with RSVP status
- Tap any day to see its events

### Tasks
- Full-featured to-do list with lists, tags, and priorities
- Subtask support with progress tracking
- Filter by: Today, Upcoming, Overdue, High Priority, Completed
- Sort by: Due Date, Priority, Title, Created
- Swipe to delete, tap to expand

### Reminders
- Time-based reminders with local notifications
- Location-based reminder support (CoreLocation)
- EventKit integration - syncs with the native Reminders app
- Priority levels (Low, Medium, High)
- "Due Soon" smart filter

### Natural Language Input
- Persistent input bar across all tabs
- Parse inputs like:
  - `"Meeting with Sarah tomorrow at 3pm"` → Calendar event
  - `"Remind me to call mom at 5pm"` → Reminder
  - `"Buy milk by Friday"` → Task
  - `"Team standup every day at 9am"` → Recurring event
- Uses Apple's `NaturalLanguage` framework + `NSDataDetector`
- Shows parse confidence score
- Smart suggestions and recent input history

### Email Integration
- **Gmail / Google Calendar** via Google OAuth2 + Calendar API v3
- **Outlook / Microsoft 365** via Microsoft OAuth2 + Graph API v1.0
- Syncs calendar events bidirectionally
- Syncs tasks (Google Tasks / Microsoft To Do)
- Secure token storage and auto-refresh

## Requirements

- Xcode 15.0+
- iOS 16.0+ deployment target
- Swift 5.9+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) for project generation

## Setup

### 1. Install XcodeGen and generate project

```bash
make setup
# or manually:
brew install xcodegen
xcodegen generate
```

### 2. Configure OAuth Credentials

Before building, add your OAuth client IDs in `ChronoApp/Services/AuthService.swift`:

#### Google OAuth
1. Go to [Google Cloud Console](https://console.cloud.google.com)
2. Create a project → Enable **Google Calendar API** and **Google Tasks API**
3. Create OAuth 2.0 credentials (iOS app)
4. Add your Client ID:
```swift
private let googleClientID = "YOUR_GOOGLE_CLIENT_ID.apps.googleusercontent.com"
```
5. Add the redirect URI `com.chronoapp.oauth` to your Google OAuth client

#### Microsoft OAuth
1. Go to [Azure Portal](https://portal.azure.com)
2. Register an app → Add permissions: `Calendars.ReadWrite`, `Tasks.ReadWrite`, `Mail.Read`
3. Add redirect URI: `com.chronoapp.oauth://oauth/callback`
4. Add your Client ID:
```swift
private let microsoftClientID = "YOUR_MICROSOFT_CLIENT_ID"
```

### 3. Update Bundle ID (optional)

Edit `project.yml` and change:
```yaml
PRODUCT_BUNDLE_IDENTIFIER: com.yourcompany.ChronoApp
```

Also update the redirect URI in `AuthService.swift` and `Info.plist`.

### 4. Open and Build

```bash
make open
# Then press Cmd+R in Xcode to build and run
```

## Project Structure

```
ChronoApp/
├── App/
│   ├── ChronoApp.swift          # @main entry point
│   └── ContentView.swift        # Root tab view + NL input bar
├── Models/
│   ├── CalendarEvent.swift      # Event model + EventSource enum
│   ├── AppTask.swift            # Task + Subtask + TaskList models
│   ├── AppReminder.swift        # Reminder + LocationTrigger models
│   ├── NLParseResult.swift      # NL parsing result model
│   └── EmailAccount.swift       # OAuth account model
├── ViewModels/
│   ├── CalendarViewModel.swift  # Calendar state + CRUD
│   ├── TasksViewModel.swift     # Tasks state + filtering
│   ├── RemindersViewModel.swift # Reminders state + notifications
│   └── NLViewModel.swift        # Natural language parsing orchestration
├── Services/
│   ├── NLParserService.swift    # NLP using NSDataDetector + NLTagger
│   ├── EventKitService.swift    # Native Calendar + Reminders bridge
│   ├── GoogleCalendarService.swift  # Google Calendar + Tasks REST API
│   ├── MicrosoftGraphService.swift  # Outlook + To Do + Graph API
│   └── AuthService.swift        # OAuth2 via ASWebAuthenticationSession
├── Views/
│   ├── Calendar/
│   │   ├── CalendarView.swift   # Month/Week/Day switcher
│   │   ├── EventDetailView.swift
│   │   └── AddEventView.swift
│   ├── Tasks/
│   │   └── TasksView.swift      # List + detail + add views
│   ├── Reminders/
│   │   └── RemindersView.swift  # List + detail + add views
│   ├── NaturalLanguage/
│   │   └── NLInputView.swift    # Input bar + result confirmation sheet
│   └── Settings/
│       └── SettingsView.swift   # Account management + preferences
└── Utils/
    ├── ColorTheme.swift         # Color extensions + event color presets
    └── DateUtils.swift          # Date helpers + formatting
```

## Architecture

- **SwiftUI** + **MVVM** pattern
- **EventKit** for native Calendar/Reminders sync
- **NaturalLanguage** + **NSDataDetector** for NL parsing
- **ASWebAuthenticationSession** for secure OAuth flows
- **UserNotifications** for local reminder notifications
- **URLSession** for REST API calls (no third-party SDKs)
- **Keychain** for OAuth tokens (device only, excluded from backups)
- **UserDefaults** for non-secret local persistence (production: consider Core Data or SwiftData)

## iPad Support

The app is universal (iPhone + iPad). On iPad:
- All views support landscape and portrait orientations
- The NL input bar adapts to the keyboard safe area
- Designed for full iPad multitasking (split view, slide over)

## Privacy

Permissions requested:
- `NSCalendarsUsageDescription` - read/write calendar events
- `NSRemindersUsageDescription` - read/write reminders
- `NSLocationWhenInUseUsageDescription` - location-based reminders
- Notification permissions - local reminder alerts

No data is sent to any server except Google/Microsoft APIs when connected.

## License

MIT License - see LICENSE file for details.
