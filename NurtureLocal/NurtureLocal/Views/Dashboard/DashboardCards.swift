//
//  DashboardCards.swift
//  NurtureLocal
//
//  Liquid Glass dashboard cards for Daily Pulse view
//

import SwiftUI

// MARK: - Last Feed Card
struct LastFeedCard: View {
    let feedingLogs: [FeedingLog]
    @Environment(\.colorScheme) var colorScheme
    @State private var timer: Timer?
    @State private var elapsedTime: TimeInterval = 0

    private var lastFeeding: FeedingLog? {
        feedingLogs.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "drop.fill")
                    .font(.system(size: 14))
                    .foregroundColor(NurtureColors.feedingBlue)

                Text("Last Feed")
                    .font(NurtureTypography.cardTitle)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Spacer()
            }

            // Main stat
            if let feeding = lastFeeding {
                Text(timeAgoString)
                    .font(NurtureTypography.statNumber)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                // Details
                HStack(spacing: 4) {
                    Text(feeding.feedingType.rawValue)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                    if let amount = feeding.amountML, amount > 0 {
                        Text("•")
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        Text("\(Int(amount))ml")
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.feedingBlue)
                    }
                }
            } else {
                Text("—")
                    .font(NurtureTypography.statNumber)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Text("No feedings logged")
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }

            Spacer(minLength: 0)

            // Today's total
            HStack {
                Text("Today:")
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Text("\(feedingLogs.totalFeedingsToday) feeds")
                    .font(NurtureTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
            }
        }
        .padding(16)
        .frame(height: 160)
        .liquidGlass(cornerRadius: 20)
        .onAppear { startTimer() }
        .onDisappear { stopTimer() }
    }

    private var timeAgoString: String {
        guard let feeding = lastFeeding else { return "—" }
        let interval = Date().timeIntervalSince(feeding.timestamp)

        let hours = Int(interval) / 3600
        let minutes = (Int(interval) % 3600) / 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            elapsedTime += 60
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Sleep Status Card
struct SleepStatusCard: View {
    let sleepLogs: [SleepLog]
    @Environment(\.colorScheme) var colorScheme
    @State private var isAnimating = false

    private var activeSleep: SleepLog? {
        sleepLogs.first { $0.isInProgress }
    }

    private var totalSleepToday: Int {
        sleepLogs.totalSleepToday
    }

    // Average sleep for age (simplified - would be more sophisticated in production)
    private let averageSleepMinutes = 840 // 14 hours for infants

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: activeSleep != nil ? "moon.zzz.fill" : "moon.fill")
                    .font(.system(size: 14))
                    .foregroundColor(NurtureColors.sleepPurple)
                    .symbolEffect(.pulse, options: .repeating, value: activeSleep != nil)

                Text(activeSleep != nil ? "Sleeping" : "Sleep Today")
                    .font(NurtureTypography.cardTitle)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Spacer()

                if activeSleep != nil {
                    Circle()
                        .fill(NurtureColors.sleepPurple)
                        .frame(width: 8, height: 8)
                        .opacity(isAnimating ? 0.3 : 1)
                        .animation(.easeInOut(duration: 1).repeatForever(), value: isAnimating)
                        .onAppear { isAnimating = true }
                }
            }

            if let active = activeSleep {
                // Currently sleeping
                Text(active.formattedDuration)
                    .font(NurtureTypography.statNumber)
                    .foregroundColor(NurtureColors.sleepPurple)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text("and counting...")
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            } else {
                // Total sleep today
                Text(sleepLogs.totalSleepTodayFormatted)
                    .font(NurtureTypography.statNumber)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                // Comparison to average
                let percentage = Double(totalSleepToday) / Double(averageSleepMinutes) * 100
                Text("\(Int(percentage))% of daily goal")
                    .font(NurtureTypography.caption)
                    .foregroundColor(percentage >= 80 ? NurtureColors.diaperGreen : NurtureColors.secondaryText(for: colorScheme))
            }

            Spacer(minLength: 0)

            // Nap count
            HStack {
                Text("Naps:")
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Text("\(sleepLogs.napCountToday) today")
                    .font(NurtureTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
            }
        }
        .padding(16)
        .frame(height: 160)
        .liquidGlass(cornerRadius: 20)
    }
}

// MARK: - Milestone Progress Card
struct MilestoneProgressCard: View {
    let milestones: [MilestoneRecord]
    let baby: Baby?
    @Environment(\.colorScheme) var colorScheme

    private var progress: Double {
        guard let baby = baby else { return 0 }
        return baby.developmentalStage.progressPercentage
    }

    var body: some View {
        HStack(spacing: 20) {
            // Progress Ring
            ZStack {
                ProgressRing(
                    progress: progress,
                    lineWidth: 10,
                    color: NurtureColors.milestoneGold
                )
                .frame(width: 80, height: 80)

                VStack(spacing: 2) {
                    Text("\(Int(progress * 100))%")
                        .font(NurtureTypography.headline)
                        .foregroundColor(NurtureColors.text(for: colorScheme))
                }
            }

            // Details
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "star.fill")
                        .font(.system(size: 14))
                        .foregroundColor(NurtureColors.milestoneGold)

                    Text("Milestone Progress")
                        .font(NurtureTypography.cardTitle)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }

                if let baby = baby {
                    Text(baby.developmentalStage.rawValue)
                        .font(NurtureTypography.headline)
                        .foregroundColor(NurtureColors.text(for: colorScheme))

                    Text(baby.developmentalStage.description)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        .lineLimit(2)
                }

                // Achieved milestones
                HStack {
                    Text("\(milestones.achievedCount) milestones achieved")
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.milestoneGold)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(20)
        .liquidGlass(cornerRadius: 24)
    }
}

// MARK: - Quick Action Button
struct QuickActionButton: View {
    let icon: String
    let label: String
    let color: Color
    let action: () -> Void

    @Environment(\.colorScheme) var colorScheme
    @State private var isPressed = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    // Outer glow
                    Circle()
                        .fill(color.opacity(0.1))
                        .frame(width: 72, height: 72)

                    // Glass background
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 64, height: 64)

                    // Color overlay
                    Circle()
                        .fill(color.opacity(colorScheme == .dark ? 0.2 : 0.1))
                        .frame(width: 64, height: 64)

                    // Border
                    Circle()
                        .stroke(color.opacity(0.3), lineWidth: 1)
                        .frame(width: 64, height: 64)

                    // Icon
                    Image(systemName: icon)
                        .font(.system(size: 24))
                        .foregroundColor(color)
                }
                .shadow(color: color.opacity(0.2), radius: 8, x: 0, y: 4)

                Text(label)
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
            }
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

// MARK: - Scale Button Style
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Diaper Summary Card
struct DiaperSummaryCard: View {
    let diaperLogs: [DiaperLog]
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 14))
                    .foregroundColor(NurtureColors.diaperGreen)

                Text("Diapers Today")
                    .font(NurtureTypography.cardTitle)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                Spacer()
            }

            HStack(spacing: 24) {
                // Wet
                VStack(spacing: 4) {
                    Text("\(diaperLogs.wetDiapersToday)")
                        .font(NurtureTypography.title2)
                        .foregroundColor(NurtureColors.feedingBlue)

                    Text("Wet")
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }

                // Dirty
                VStack(spacing: 4) {
                    Text("\(diaperLogs.dirtyDiapersToday)")
                        .font(NurtureTypography.title2)
                        .foregroundColor(NurtureColors.diaperGreen)

                    Text("Dirty")
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }

                Spacer()

                // Last change
                if let last = diaperLogs.lastDiaper {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Last")
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                        Text(last.formattedTime)
                            .font(NurtureTypography.subheadline)
                            .foregroundColor(NurtureColors.text(for: colorScheme))
                    }
                }
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 20)
    }
}

#Preview {
    VStack(spacing: 20) {
        HStack(spacing: 16) {
            LastFeedCard(feedingLogs: [])
            SleepStatusCard(sleepLogs: [])
        }

        MilestoneProgressCard(milestones: [], baby: nil)

        HStack(spacing: 24) {
            QuickActionButton(icon: "drop.fill", label: "Feed", color: NurtureColors.feedingBlue) {}
            QuickActionButton(icon: "moon.zzz.fill", label: "Sleep", color: NurtureColors.sleepPurple) {}
            QuickActionButton(icon: "leaf.fill", label: "Diaper", color: NurtureColors.diaperGreen) {}
        }
    }
    .padding()
    .background(AnimatedGradientBackground())
}
