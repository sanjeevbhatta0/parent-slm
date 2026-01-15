//
//  NurtureLocalApp.swift
//  NurtureLocal
//
//  Privacy-First AI Parenting Assistant
//

import SwiftUI
import SwiftData

@main
struct NurtureLocalApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var subscriptionManager = SubscriptionManager()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            BabyLog.self,
            UserProfile.self,
            Baby.self,
            FeedingLog.self,
            SleepLog.self,
            DiaperLog.self,
            MilestoneRecord.self,
            ChatMessage.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none // Privacy-first: no cloud sync by default
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(subscriptionManager)
                .preferredColorScheme(appState.colorScheme)
        }
        .modelContainer(sharedModelContainer)
    }
}

// MARK: - App State
@MainActor
class AppState: ObservableObject {
    @Published var colorScheme: ColorScheme? = nil
    @Published var isOnboardingComplete: Bool = false
    @Published var selectedTab: TabSelection = .dashboard
    @Published var currentBaby: Baby?

    init() {
        isOnboardingComplete = UserDefaults.standard.bool(forKey: "onboardingComplete")
    }

    func completeOnboarding() {
        isOnboardingComplete = true
        UserDefaults.standard.set(true, forKey: "onboardingComplete")
    }
}

enum TabSelection: Int, CaseIterable {
    case dashboard = 0
    case chat = 1
    case analytics = 2
    case settings = 3
}
