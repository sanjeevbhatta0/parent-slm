//
//  MainDashboardView.swift
//  NurtureLocal
//
//  The "Command Center" - Interactive dashboard with Daily Pulse view
//

import SwiftUI
import SwiftData

struct MainDashboardView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \FeedingLog.timestamp, order: .reverse) private var feedingLogs: [FeedingLog]
    @Query(sort: \SleepLog.startTime, order: .reverse) private var sleepLogs: [SleepLog]
    @Query(sort: \DiaperLog.timestamp, order: .reverse) private var diaperLogs: [DiaperLog]
    @Query private var milestones: [MilestoneRecord]

    @State private var showFeedingSheet = false
    @State private var showSleepSheet = false
    @State private var showDiaperSheet = false
    @State private var selectedCard: DashboardCard?

    var body: some View {
        NavigationStack {
            ZStack {
                // Animated gradient background
                AnimatedGradientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        // Header
                        headerSection

                        // Daily Pulse Cards
                        dailyPulseSection

                        // Quick Actions
                        quickActionsSection

                        // Recent Activity
                        recentActivitySection

                        Spacer(minLength: 100)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    babySelector
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    notificationButton
                }
            }
        }
        .sheet(isPresented: $showFeedingSheet) {
            LogFeedingSheet()
        }
        .sheet(isPresented: $showSleepSheet) {
            LogSleepSheet()
        }
        .sheet(isPresented: $showDiaperSheet) {
            LogDiaperSheet()
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(greeting)
                .font(NurtureTypography.title2)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            if let baby = appState.currentBaby {
                Text("\(baby.name) is \(baby.ageDescription)")
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<5: return "Late night, parent hero"
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<21: return "Good evening"
        default: return "Good night"
        }
    }

    // MARK: - Daily Pulse Section
    private var dailyPulseSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Daily Pulse")
                .font(NurtureTypography.headline)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ], spacing: 16) {
                // Last Feed Card
                LastFeedCard(feedingLogs: feedingLogs)
                    .parallaxEffect(intensity: 15)

                // Sleep Status Card
                SleepStatusCard(sleepLogs: sleepLogs)
                    .parallaxEffect(intensity: 15)
            }

            // Milestone Progress Card (Full Width)
            MilestoneProgressCard(milestones: milestones, baby: appState.currentBaby)
                .parallaxEffect(intensity: 20)
        }
    }

    // MARK: - Quick Actions Section
    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Quick Actions")
                .font(NurtureTypography.headline)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            HStack(spacing: 24) {
                Spacer()

                // Feed Button
                QuickActionButton(
                    icon: "drop.fill",
                    label: "Feed",
                    color: NurtureColors.feedingBlue
                ) {
                    showFeedingSheet = true
                }

                // Sleep Button
                QuickActionButton(
                    icon: "moon.zzz.fill",
                    label: "Sleep",
                    color: NurtureColors.sleepPurple
                ) {
                    showSleepSheet = true
                }

                // Diaper Button
                QuickActionButton(
                    icon: "leaf.fill",
                    label: "Diaper",
                    color: NurtureColors.diaperGreen
                ) {
                    showDiaperSheet = true
                }

                Spacer()
            }
            .padding(.vertical, 8)
        }
    }

    // MARK: - Recent Activity Section
    private var recentActivitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Recent Activity")
                    .font(NurtureTypography.headline)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Spacer()

                Button("See All") {
                    // Navigate to full activity log
                }
                .font(NurtureTypography.subheadline)
                .foregroundColor(NurtureColors.sageFallback)
            }

            VStack(spacing: 12) {
                ForEach(recentActivities.prefix(5)) { activity in
                    ActivityRow(activity: activity)
                }

                if recentActivities.isEmpty {
                    EmptyActivityView()
                }
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
        }
    }

    private var recentActivities: [ActivityItem] {
        var activities: [ActivityItem] = []

        // Add feeding activities
        for log in feedingLogs.prefix(3) {
            activities.append(ActivityItem(
                id: log.id,
                type: .feeding,
                title: "\(log.feedingType.rawValue) feeding",
                subtitle: log.formattedAmount,
                timestamp: log.timestamp,
                icon: "drop.fill",
                color: NurtureColors.feedingBlue
            ))
        }

        // Add sleep activities
        for log in sleepLogs.prefix(3) {
            activities.append(ActivityItem(
                id: log.id,
                type: .sleep,
                title: log.isInProgress ? "Sleeping now" : "Slept",
                subtitle: log.formattedDuration,
                timestamp: log.startTime,
                icon: "moon.zzz.fill",
                color: NurtureColors.sleepPurple
            ))
        }

        // Add diaper activities
        for log in diaperLogs.prefix(3) {
            activities.append(ActivityItem(
                id: log.id,
                type: .diaper,
                title: "\(log.type.rawValue) diaper",
                subtitle: nil,
                timestamp: log.timestamp,
                icon: "leaf.fill",
                color: NurtureColors.diaperGreen
            ))
        }

        return activities.sorted { $0.timestamp > $1.timestamp }
    }

    // MARK: - Toolbar Items
    private var babySelector: some View {
        Button {
            // Show baby selector
        } label: {
            HStack(spacing: 8) {
                if let baby = appState.currentBaby {
                    Circle()
                        .fill(NurtureColors.sageFallback.opacity(0.2))
                        .frame(width: 32, height: 32)
                        .overlay {
                            Text(String(baby.name.prefix(1)))
                                .font(NurtureTypography.headline)
                                .foregroundColor(NurtureColors.sageFallback)
                        }

                    Text(baby.name)
                        .font(NurtureTypography.headline)
                        .foregroundColor(NurtureColors.text(for: colorScheme))

                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }
            }
        }
    }

    private var notificationButton: some View {
        Button {
            // Show notifications
        } label: {
            Image(systemName: "bell.fill")
                .font(.system(size: 18))
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
        }
    }
}

// MARK: - Dashboard Card Enum
enum DashboardCard: Identifiable {
    case feeding, sleep, diaper, milestone

    var id: String {
        switch self {
        case .feeding: return "feeding"
        case .sleep: return "sleep"
        case .diaper: return "diaper"
        case .milestone: return "milestone"
        }
    }
}

// MARK: - Activity Item Model
struct ActivityItem: Identifiable {
    let id: UUID
    let type: ActivityType
    let title: String
    let subtitle: String?
    let timestamp: Date
    let icon: String
    let color: Color

    enum ActivityType {
        case feeding, sleep, diaper, milestone
    }

    var timeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}

// MARK: - Activity Row
struct ActivityRow: View {
    let activity: ActivityItem
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Circle()
                .fill(activity.color.opacity(0.15))
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: activity.icon)
                        .font(.system(size: 16))
                        .foregroundColor(activity.color)
                }

            // Content
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.title)
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                if let subtitle = activity.subtitle {
                    Text(subtitle)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }
            }

            Spacer()

            // Time
            Text(activity.timeAgo)
                .font(NurtureTypography.caption)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
        }
    }
}

// MARK: - Empty Activity View
struct EmptyActivityView: View {
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 32))
                .foregroundColor(NurtureColors.sageFallback.opacity(0.5))

            Text("No activity yet today")
                .font(NurtureTypography.subheadline)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

            Text("Use the quick actions to start logging")
                .font(NurtureTypography.caption)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme).opacity(0.7))
        }
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    MainDashboardView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
        .modelContainer(for: [Baby.self, FeedingLog.self, SleepLog.self, DiaperLog.self], inMemory: true)
}
