import SwiftUI

// MARK: - ChronoApp

@main
struct ChronoApp: App {

    @StateObject private var calendarViewModel = CalendarViewModel()
    @StateObject private var tasksViewModel = TasksViewModel()
    @StateObject private var remindersViewModel = RemindersViewModel()
    @StateObject private var nlViewModel = NLViewModel()
    @StateObject private var authService = AuthService.shared

    init() {
        // Configure tab bar appearance
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithOpaqueBackground()
        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance

        // Configure navigation bar appearance
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(calendarViewModel)
                .environmentObject(tasksViewModel)
                .environmentObject(remindersViewModel)
                .environmentObject(nlViewModel)
                .environmentObject(authService)
                .onAppear {
                    // Wire NLViewModel to other ViewModels
                    nlViewModel.calendarViewModel = calendarViewModel
                    nlViewModel.tasksViewModel = tasksViewModel
                    nlViewModel.remindersViewModel = remindersViewModel
                }
        }
    }
}
