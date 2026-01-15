//
//  ContentView.swift
//  NurtureLocal
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.modelContext) private var modelContext
    @Query private var babies: [Baby]

    var body: some View {
        Group {
            if !appState.isOnboardingComplete {
                OnboardingView()
            } else if babies.isEmpty {
                AddBabyView(isInitialSetup: true)
            } else {
                MainTabView()
                    .onAppear {
                        if appState.currentBaby == nil {
                            appState.currentBaby = babies.first
                        }
                    }
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: appState.isOnboardingComplete)
    }
}

// MARK: - Main Tab View
struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @Namespace private var animation

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            MainDashboardView()
                .tabItem {
                    Label("Dashboard", systemImage: "heart.circle.fill")
                }
                .tag(TabSelection.dashboard)

            ChatView()
                .tabItem {
                    Label("AI Expert", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(TabSelection.chat)

            AnalyticsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.xyaxis.line")
                }
                .tag(TabSelection.analytics)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(TabSelection.settings)
        }
        .tint(NurtureColors.sage)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
        .modelContainer(for: [Baby.self, BabyLog.self], inMemory: true)
}
