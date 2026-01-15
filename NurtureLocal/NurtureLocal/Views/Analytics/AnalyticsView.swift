//
//  AnalyticsView.swift
//  NurtureLocal
//
//  Smart Analytics & "Pattern Whisperer" tab
//

import SwiftUI
import SwiftData
import Charts

struct AnalyticsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \SleepLog.startTime, order: .reverse) private var sleepLogs: [SleepLog]
    @Query(sort: \FeedingLog.timestamp, order: .reverse) private var feedingLogs: [FeedingLog]
    @Query(sort: \DiaperLog.timestamp, order: .reverse) private var diaperLogs: [DiaperLog]

    @State private var selectedTimeRange: TimeRange = .week
    @State private var showPatternWhisperer = false

    enum TimeRange: String, CaseIterable {
        case day = "Today"
        case week = "Week"
        case month = "Month"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        // Time Range Picker
                        timeRangePicker

                        // Pattern Whisperer Card
                        patternWhispererCard

                        // Sleep Chart
                        sleepChartSection

                        // Feeding Chart
                        feedingChartSection

                        // Diaper Summary
                        diaperSummarySection

                        Spacer(minLength: 100)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .navigationTitle("Analytics")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showPatternWhisperer) {
                PatternWhispererSheet()
            }
            .sheet(isPresented: $subscriptionManager.showPaywall) {
                PaywallView()
            }
        }
    }

    // MARK: - Time Range Picker
    private var timeRangePicker: some View {
        Picker("Time Range", selection: $selectedTimeRange) {
            ForEach(TimeRange.allCases, id: \.self) { range in
                Text(range.rawValue).tag(range)
            }
        }
        .pickerStyle(.segmented)
    }

    // MARK: - Pattern Whisperer Card
    private var patternWhispererCard: some View {
        Button {
            if subscriptionManager.canUsePatternWhisperer {
                showPatternWhisperer = true
            } else {
                subscriptionManager.triggerPaywall(for: .patternWhisperer)
            }
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [NurtureColors.sleepPurple, NurtureColors.sageFallback],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 50, height: 50)

                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 22))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Pattern Whisperer")
                            .font(NurtureTypography.headline)
                            .foregroundColor(NurtureColors.text(for: colorScheme))

                        if !subscriptionManager.canUsePatternWhisperer {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundColor(NurtureColors.milestoneGold)
                        }
                    }

                    Text("AI-powered insights from your baby's data")
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sleep Chart
    private var sleepChartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "moon.zzz.fill")
                    .foregroundColor(NurtureColors.sleepPurple)

                Text("Sleep")
                    .font(NurtureTypography.headline)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Spacer()

                Text(sleepLogs.totalSleepTodayFormatted)
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.sleepPurple)
            }

            Chart {
                ForEach(sleepChartData, id: \.date) { dataPoint in
                    BarMark(
                        x: .value("Day", dataPoint.date, unit: .day),
                        y: .value("Hours", dataPoint.hours)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NurtureColors.sleepPurple, NurtureColors.sleepPurple.opacity(0.6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .cornerRadius(6)
                }

                // Average line
                RuleMark(y: .value("Average", averageSleepHours))
                    .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 5]))
                    .foregroundStyle(NurtureColors.sageFallback)
                    .annotation(position: .trailing, alignment: .leading) {
                        Text("Avg")
                            .font(NurtureTypography.caption2)
                            .foregroundColor(NurtureColors.sageFallback)
                    }
            }
            .frame(height: 200)
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let hours = value.as(Double.self) {
                            Text("\(Int(hours))h")
                                .font(NurtureTypography.caption2)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                }
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
        }
    }

    private var sleepChartData: [SleepDataPoint] {
        let calendar = Calendar.current
        let days = daysForSelectedRange

        return (0..<days).compactMap { dayOffset -> SleepDataPoint? in
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { return nil }
            let dayStart = calendar.startOfDay(for: date)

            let dayTotal = sleepLogs
                .filter { calendar.isDate($0.startTime, inSameDayAs: dayStart) }
                .compactMap { $0.durationMinutes }
                .reduce(0, +)

            return SleepDataPoint(date: dayStart, hours: Double(dayTotal) / 60.0)
        }.reversed()
    }

    private var averageSleepHours: Double {
        guard !sleepChartData.isEmpty else { return 0 }
        return sleepChartData.map(\.hours).reduce(0, +) / Double(sleepChartData.count)
    }

    // MARK: - Feeding Chart
    private var feedingChartSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "drop.fill")
                    .foregroundColor(NurtureColors.feedingBlue)

                Text("Feeding")
                    .font(NurtureTypography.headline)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Spacer()

                Text("\(feedingLogs.totalFeedingsToday) today")
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.feedingBlue)
            }

            Chart {
                ForEach(feedingChartData, id: \.date) { dataPoint in
                    LineMark(
                        x: .value("Day", dataPoint.date, unit: .day),
                        y: .value("Count", dataPoint.count)
                    )
                    .foregroundStyle(NurtureColors.feedingBlue)
                    .lineStyle(StrokeStyle(lineWidth: 3))

                    PointMark(
                        x: .value("Day", dataPoint.date, unit: .day),
                        y: .value("Count", dataPoint.count)
                    )
                    .foregroundStyle(NurtureColors.feedingBlue)
                }

                ForEach(feedingChartData, id: \.date) { dataPoint in
                    AreaMark(
                        x: .value("Day", dataPoint.date, unit: .day),
                        y: .value("Count", dataPoint.count)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NurtureColors.feedingBlue.opacity(0.3), .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }
            }
            .frame(height: 180)
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                }
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
        }
    }

    private var feedingChartData: [FeedingDataPoint] {
        let calendar = Calendar.current
        let days = daysForSelectedRange

        return (0..<days).compactMap { dayOffset -> FeedingDataPoint? in
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: Date()) else { return nil }
            let dayStart = calendar.startOfDay(for: date)

            let count = feedingLogs
                .filter { calendar.isDate($0.timestamp, inSameDayAs: dayStart) }
                .count

            return FeedingDataPoint(date: dayStart, count: count)
        }.reversed()
    }

    // MARK: - Diaper Summary
    private var diaperSummarySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "leaf.fill")
                    .foregroundColor(NurtureColors.diaperGreen)

                Text("Diapers")
                    .font(NurtureTypography.headline)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Spacer()
            }

            HStack(spacing: 20) {
                DiaperStatCard(
                    title: "Wet",
                    count: diaperLogs.wetDiapersToday,
                    icon: "drop.fill",
                    color: NurtureColors.feedingBlue
                )

                DiaperStatCard(
                    title: "Dirty",
                    count: diaperLogs.dirtyDiapersToday,
                    icon: "circle.fill",
                    color: NurtureColors.diaperGreen
                )

                DiaperStatCard(
                    title: "Total",
                    count: diaperLogs.totalDiapersToday,
                    icon: "sum",
                    color: NurtureColors.sageFallback
                )
            }
            .padding(16)
            .liquidGlass(cornerRadius: 20)
        }
    }

    // MARK: - Helpers
    private var daysForSelectedRange: Int {
        switch selectedTimeRange {
        case .day: return 1
        case .week: return 7
        case .month: return 30
        }
    }
}

// MARK: - Data Points
struct SleepDataPoint {
    let date: Date
    let hours: Double
}

struct FeedingDataPoint {
    let date: Date
    let count: Int
}

// MARK: - Diaper Stat Card
struct DiaperStatCard: View {
    let title: String
    let count: Int
    let icon: String
    let color: Color

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(color)

            Text("\(count)")
                .font(NurtureTypography.title2)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            Text(title)
                .font(NurtureTypography.caption)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Pattern Whisperer Sheet
struct PatternWhispererSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var isAnalyzing = false
    @State private var analysis: PatternAnalysis?

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        // Header
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [NurtureColors.sleepPurple, NurtureColors.sageFallback],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 80, height: 80)

                                Image(systemName: "wand.and.stars")
                                    .font(.system(size: 32))
                                    .foregroundColor(.white)
                            }

                            Text("Pattern Whisperer")
                                .font(NurtureTypography.title2)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            Text("AI-powered analysis of your baby's patterns")
                                .font(NurtureTypography.body)
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 20)

                        if isAnalyzing {
                            ProgressView("Analyzing patterns...")
                                .padding(40)
                        } else if let analysis = analysis {
                            // Show analysis results
                            VStack(alignment: .leading, spacing: 16) {
                                Text("Insights")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                Text(analysis.rawAnalysis)
                                    .font(NurtureTypography.body)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))
                                    .padding(16)
                                    .liquidGlass(cornerRadius: 16)

                                Text("Generated \(analysis.generatedAt.formatted())")
                                    .font(NurtureTypography.caption)
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                            .padding(.horizontal)
                        } else {
                            // Analyze button
                            Button {
                                Task {
                                    await analyze()
                                }
                            } label: {
                                Text("Analyze Patterns")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(PrimaryButtonStyle())
                            .padding(.horizontal)
                        }
                    }
                    .padding()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func analyze() async {
        guard let baby = appState.currentBaby else { return }

        isAnalyzing = true
        defer { isAnalyzing = false }

        let aiService = AIService()
        aiService.configure(with: modelContext)

        do {
            try await aiService.loadModel()
            analysis = try await aiService.analyzePatterns(for: baby)
        } catch {
            // Handle error
        }
    }
}

#Preview {
    AnalyticsView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
        .modelContainer(for: [SleepLog.self, FeedingLog.self, DiaperLog.self], inMemory: true)
}
