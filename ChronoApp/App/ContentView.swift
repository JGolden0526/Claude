import SwiftUI

// MARK: - ContentView
/// Root view: tab bar with Calendar, Tasks, Reminders, Settings.
/// The NL input bar floats persistently above the tab bar on all tabs.

struct ContentView: View {
    @EnvironmentObject var calendarViewModel: CalendarViewModel
    @EnvironmentObject var tasksViewModel: TasksViewModel
    @EnvironmentObject var remindersViewModel: RemindersViewModel
    @EnvironmentObject var nlViewModel: NLViewModel
    @EnvironmentObject var authService: AuthService

    @State private var selectedTab: AppTab = .calendar

    var body: some View {
        ZStack(alignment: .bottom) {
            // Main tab view
            TabView(selection: $selectedTab) {
                CalendarView()
                    .tabItem {
                        Label("Calendar", systemImage: "calendar")
                    }
                    .tag(AppTab.calendar)

                TasksView()
                    .tabItem {
                        Label("Tasks", systemImage: "checkmark.circle")
                    }
                    .tag(AppTab.tasks)
                    .badge(tasksViewModel.overdueCount > 0 ? tasksViewModel.overdueCount : 0)

                RemindersView()
                    .tabItem {
                        Label("Reminders", systemImage: "bell")
                    }
                    .tag(AppTab.reminders)
                    .badge(remindersViewModel.overdueCount > 0 ? remindersViewModel.overdueCount : 0)

                SettingsView()
                    .tabItem {
                        Label("Settings", systemImage: "gear")
                    }
                    .tag(AppTab.settings)
            }
            .safeAreaInset(edge: .bottom) {
                NLInputBar()
                    .environmentObject(nlViewModel)
            }
        }
    }
}

// MARK: - AppTab

enum AppTab: Hashable {
    case calendar, tasks, reminders, settings
}

// MARK: - Preview

#Preview {
    ContentView()
        .environmentObject(CalendarViewModel())
        .environmentObject(TasksViewModel())
        .environmentObject(RemindersViewModel())
        .environmentObject(NLViewModel())
        .environmentObject(AuthService.shared)
}
