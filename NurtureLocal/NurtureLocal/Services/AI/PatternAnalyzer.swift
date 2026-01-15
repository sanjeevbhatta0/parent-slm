//
//  PatternAnalyzer.swift
//  NurtureLocal
//
//  On-device pattern analysis for baby care data
//  Identifies trends, correlations, and actionable insights
//

import Foundation
import SwiftData

/// PatternAnalyzer performs statistical analysis on baby care data
/// to identify patterns and generate insights without using AI
final class PatternAnalyzer {
    // MARK: - Analysis Types
    struct AnalysisResult {
        let sleepPatterns: [SleepPattern]
        let feedingPatterns: [FeedingPattern]
        let correlations: [Correlation]
        let alerts: [Alert]
        let summary: String
        let generatedAt: Date
    }

    struct SleepPattern {
        let type: PatternType
        let description: String
        let confidence: Double
        let recommendation: String?

        enum PatternType: String {
            case shortNaps = "Short Naps"
            case inconsistentBedtime = "Inconsistent Bedtime"
            case nightWaking = "Night Waking Pattern"
            case goodSleepRoutine = "Good Sleep Routine"
            case sleepRegression = "Possible Sleep Regression"
            case overtired = "Overtired Signs"
        }
    }

    struct FeedingPattern {
        let type: PatternType
        let description: String
        let confidence: Double
        let recommendation: String?

        enum PatternType: String {
            case clusterFeeding = "Cluster Feeding"
            case growthSpurt = "Possible Growth Spurt"
            case regularSchedule = "Regular Schedule"
            case feedingDecline = "Feeding Decline"
            case nightFeeding = "Night Feeding Pattern"
        }
    }

    struct Correlation {
        let factor1: String
        let factor2: String
        let relationship: String
        let strength: Double // -1 to 1
    }

    struct Alert {
        let severity: Severity
        let title: String
        let description: String
        let action: String?

        enum Severity: String {
            case info = "Info"
            case attention = "Attention"
            case concern = "Concern"
        }
    }

    // MARK: - Analysis
    func analyze(
        baby: Baby,
        sleepLogs: [SleepLog],
        feedingLogs: [FeedingLog],
        diaperLogs: [DiaperLog],
        days: Int = 7
    ) -> AnalysisResult {
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -days, to: Date())!

        // Filter to analysis period
        let recentSleep = sleepLogs.filter { $0.startTime >= startDate }
        let recentFeeding = feedingLogs.filter { $0.timestamp >= startDate }
        let recentDiaper = diaperLogs.filter { $0.timestamp >= startDate }

        // Perform analyses
        let sleepPatterns = analyzeSleepPatterns(recentSleep, baby: baby)
        let feedingPatterns = analyzeFeedingPatterns(recentFeeding, baby: baby)
        let correlations = findCorrelations(sleep: recentSleep, feeding: recentFeeding)
        let alerts = generateAlerts(
            baby: baby,
            sleep: recentSleep,
            feeding: recentFeeding,
            diaper: recentDiaper
        )

        // Generate summary
        let summary = generateSummary(
            baby: baby,
            sleepPatterns: sleepPatterns,
            feedingPatterns: feedingPatterns,
            alerts: alerts
        )

        return AnalysisResult(
            sleepPatterns: sleepPatterns,
            feedingPatterns: feedingPatterns,
            correlations: correlations,
            alerts: alerts,
            summary: summary,
            generatedAt: Date()
        )
    }

    // MARK: - Sleep Analysis
    private func analyzeSleepPatterns(_ logs: [SleepLog], baby: Baby) -> [SleepPattern] {
        var patterns: [SleepPattern] = []

        guard !logs.isEmpty else { return patterns }

        // Calculate statistics
        let napLogs = logs.filter { $0.sleepType != .nightSleep }
        let nightLogs = logs.filter { $0.sleepType == .nightSleep }

        let napDurations = napLogs.compactMap { $0.durationMinutes }
        let avgNapDuration = napDurations.isEmpty ? 0 : napDurations.reduce(0, +) / napDurations.count

        // Short naps pattern
        let shortNapThreshold = 30 // minutes
        let shortNapCount = napDurations.filter { $0 < shortNapThreshold }.count
        if shortNapCount > napDurations.count / 2 && napDurations.count >= 3 {
            patterns.append(SleepPattern(
                type: .shortNaps,
                description: "More than half of naps are under 30 minutes (avg: \(avgNapDuration) min).",
                confidence: Double(shortNapCount) / Double(napDurations.count),
                recommendation: "Try extending the wake window slightly before naps, or ensure the sleep environment is dark and quiet."
            ))
        }

        // Inconsistent bedtime
        let bedtimes = nightLogs.map { Calendar.current.component(.hour, from: $0.startTime) * 60 + Calendar.current.component(.minute, from: $0.startTime) }
        if bedtimes.count >= 3 {
            let avgBedtime = bedtimes.reduce(0, +) / bedtimes.count
            let variance = bedtimes.map { abs($0 - avgBedtime) }.reduce(0, +) / bedtimes.count
            if variance > 60 { // More than 1 hour variance
                patterns.append(SleepPattern(
                    type: .inconsistentBedtime,
                    description: "Bedtime varies by more than an hour between days.",
                    confidence: min(Double(variance) / 120.0, 1.0),
                    recommendation: "Try establishing a consistent bedtime routine. Babies thrive on predictability."
                ))
            }
        }

        // Good sleep routine (positive pattern)
        if avgNapDuration >= 45 && shortNapCount < napDurations.count / 3 {
            patterns.append(SleepPattern(
                type: .goodSleepRoutine,
                description: "Great job! \(baby.name) is getting solid naps averaging \(avgNapDuration) minutes.",
                confidence: 0.8,
                recommendation: nil
            ))
        }

        // Check for overtired signs
        let totalDailySleep = calculateDailySleepAverages(logs)
        let expectedSleep = expectedSleepForAge(baby.ageInDays)
        if let avgDaily = totalDailySleep.average, avgDaily < expectedSleep * 0.7 {
            patterns.append(SleepPattern(
                type: .overtired,
                description: "\(baby.name) may be getting less sleep than recommended for their age.",
                confidence: 0.7,
                recommendation: "Watch for tired cues earlier and try offering more sleep opportunities."
            ))
        }

        return patterns
    }

    // MARK: - Feeding Analysis
    private func analyzeFeedingPatterns(_ logs: [FeedingLog], baby: Baby) -> [FeedingPattern] {
        var patterns: [FeedingPattern] = []

        guard !logs.isEmpty else { return patterns }

        // Group by day
        let calendar = Calendar.current
        var feedingsByDay: [Date: [FeedingLog]] = [:]
        for log in logs {
            let dayStart = calendar.startOfDay(for: log.timestamp)
            feedingsByDay[dayStart, default: []].append(log)
        }

        // Calculate daily feeding counts
        let dailyCounts = feedingsByDay.values.map { $0.count }
        let avgDailyFeedings = dailyCounts.isEmpty ? 0 : dailyCounts.reduce(0, +) / dailyCounts.count

        // Check for cluster feeding (many feedings in short period)
        for (_, dayLogs) in feedingsByDay {
            let sortedLogs = dayLogs.sorted { $0.timestamp < $1.timestamp }
            var clusterCount = 0

            for i in 1..<sortedLogs.count {
                let interval = sortedLogs[i].timestamp.timeIntervalSince(sortedLogs[i-1].timestamp)
                if interval < 3600 { // Less than 1 hour apart
                    clusterCount += 1
                }
            }

            if clusterCount >= 3 {
                patterns.append(FeedingPattern(
                    type: .clusterFeeding,
                    description: "Cluster feeding detected - multiple feeds close together.",
                    confidence: 0.8,
                    recommendation: "Cluster feeding is normal, especially in the evening. It may indicate a growth spurt."
                ))
                break
            }
        }

        // Check for growth spurt (sudden increase)
        if dailyCounts.count >= 3 {
            let recentAvg = Array(dailyCounts.suffix(3)).reduce(0, +) / 3
            let previousAvg = dailyCounts.count > 3
                ? Array(dailyCounts.prefix(dailyCounts.count - 3)).reduce(0, +) / max(dailyCounts.count - 3, 1)
                : recentAvg

            if recentAvg > previousAvg + 2 {
                patterns.append(FeedingPattern(
                    type: .growthSpurt,
                    description: "Feeding frequency has increased recently (from ~\(previousAvg) to ~\(recentAvg) per day).",
                    confidence: 0.7,
                    recommendation: "This increase may indicate a growth spurt. Feed on demand and it should normalize in a few days."
                ))
            }
        }

        // Regular schedule (positive)
        let intervals = calculateFeedingIntervals(logs)
        if let avgInterval = intervals.average {
            let variance = intervals.map { abs($0 - avgInterval) }.reduce(0.0, +) / Double(max(intervals.count, 1))
            if variance < 30 && intervals.count >= 5 { // Less than 30 min variance
                patterns.append(FeedingPattern(
                    type: .regularSchedule,
                    description: "Great feeding rhythm! Feeds are consistently about \(Int(avgInterval)) minutes apart.",
                    confidence: 0.85,
                    recommendation: nil
                ))
            }
        }

        return patterns
    }

    // MARK: - Correlations
    private func findCorrelations(sleep: [SleepLog], feeding: [FeedingLog]) -> [Correlation] {
        var correlations: [Correlation] = []

        guard !sleep.isEmpty && !feeding.isEmpty else { return correlations }

        let calendar = Calendar.current

        // Check correlation between nap duration and subsequent feeding
        let napLogs = sleep.filter { $0.sleepType != .nightSleep }.sorted { $0.endTime ?? $0.startTime < $1.endTime ?? $1.startTime }

        var napToFeedIntervals: [(napDuration: Int, feedInterval: Double)] = []
        for nap in napLogs {
            guard let napEnd = nap.endTime, let napDuration = nap.durationMinutes else { continue }

            // Find first feeding after nap
            if let nextFeed = feeding.first(where: { $0.timestamp > napEnd }) {
                let interval = nextFeed.timestamp.timeIntervalSince(napEnd) / 60.0 // in minutes
                if interval < 180 { // Within 3 hours
                    napToFeedIntervals.append((napDuration, interval))
                }
            }
        }

        if napToFeedIntervals.count >= 5 {
            // Simple correlation check
            let shortNapFeeds = napToFeedIntervals.filter { $0.napDuration < 30 }.map { $0.feedInterval }
            let longNapFeeds = napToFeedIntervals.filter { $0.napDuration >= 45 }.map { $0.feedInterval }

            if let shortAvg = shortNapFeeds.average, let longAvg = longNapFeeds.average {
                if shortAvg < longAvg - 15 {
                    correlations.append(Correlation(
                        factor1: "Short naps",
                        factor2: "Earlier feeding",
                        relationship: "Short naps tend to lead to earlier feeding requests",
                        strength: 0.6
                    ))
                }
            }
        }

        return correlations
    }

    // MARK: - Alerts
    private func generateAlerts(
        baby: Baby,
        sleep: [SleepLog],
        feeding: [FeedingLog],
        diaper: [DiaperLog]
    ) -> [Alert] {
        var alerts: [Alert] = []

        let calendar = Calendar.current
        let last24Hours = calendar.date(byAdding: .hour, value: -24, to: Date())!

        // Check wet diaper count (hydration indicator)
        let recentDiapers = diaper.filter { $0.timestamp >= last24Hours }
        let wetDiaperCount = recentDiapers.filter { $0.type == .wet || $0.type == .both }.count

        if wetDiaperCount < 4 && baby.ageInDays > 3 {
            alerts.append(Alert(
                severity: .attention,
                title: "Low Wet Diaper Count",
                description: "Only \(wetDiaperCount) wet diapers in the last 24 hours. Expected at least 4-6.",
                action: "Monitor hydration and consider consulting your pediatrician if this continues."
            ))
        }

        // Check for very long time since last feed
        if let lastFeed = feeding.sorted(by: { $0.timestamp > $1.timestamp }).first {
            let hoursSinceLastFeed = Date().timeIntervalSince(lastFeed.timestamp) / 3600
            let maxHours: Double = baby.ageInDays < 30 ? 4 : 6

            if hoursSinceLastFeed > maxHours {
                alerts.append(Alert(
                    severity: .attention,
                    title: "Extended Time Since Last Feed",
                    description: "It's been \(Int(hoursSinceLastFeed)) hours since the last feeding.",
                    action: "Consider offering a feed if baby is awake."
                ))
            }
        }

        // Sleep deprivation warning
        let recentSleep = sleep.filter { $0.startTime >= last24Hours }
        let totalSleepMinutes = recentSleep.compactMap { $0.durationMinutes }.reduce(0, +)
        let expectedMinutes = expectedSleepForAge(baby.ageInDays) * 60

        if totalSleepMinutes < expectedMinutes / 2 {
            alerts.append(Alert(
                severity: .concern,
                title: "Low Sleep Total",
                description: "\(baby.name) has only slept \(totalSleepMinutes / 60) hours in the last 24 hours.",
                action: "Try creating a calm environment and watch for sleepy cues."
            ))
        }

        // Positive alert
        if wetDiaperCount >= 6 && totalSleepMinutes >= Int(Double(expectedMinutes) * 0.8) {
            alerts.append(Alert(
                severity: .info,
                title: "Great Day!",
                description: "Good hydration and sleep numbers today. Keep up the great work!",
                action: nil
            ))
        }

        return alerts
    }

    // MARK: - Summary Generation
    private func generateSummary(
        baby: Baby,
        sleepPatterns: [SleepPattern],
        feedingPatterns: [FeedingPattern],
        alerts: [Alert]
    ) -> String {
        var summary = "**Pattern Analysis for \(baby.name)**\n\n"

        // Highlight concerns first
        let concerns = alerts.filter { $0.severity == .concern }
        if !concerns.isEmpty {
            summary += "⚠️ **Areas to Watch:**\n"
            for concern in concerns {
                summary += "• \(concern.title): \(concern.description)\n"
            }
            summary += "\n"
        }

        // Key findings
        summary += "**Key Findings:**\n"

        // Sleep insights
        if let sleepPattern = sleepPatterns.first {
            summary += "• Sleep: \(sleepPattern.description)\n"
            if let rec = sleepPattern.recommendation {
                summary += "  💡 \(rec)\n"
            }
        }

        // Feeding insights
        if let feedingPattern = feedingPatterns.first {
            summary += "• Feeding: \(feedingPattern.description)\n"
            if let rec = feedingPattern.recommendation {
                summary += "  💡 \(rec)\n"
            }
        }

        // Positive notes
        let positives = alerts.filter { $0.severity == .info }
        if !positives.isEmpty {
            summary += "\n✨ **Wins:**\n"
            for positive in positives {
                summary += "• \(positive.title)\n"
            }
        }

        return summary
    }

    // MARK: - Helpers
    private func calculateDailySleepAverages(_ logs: [SleepLog]) -> [Int] {
        let calendar = Calendar.current
        var sleepByDay: [Date: Int] = [:]

        for log in logs {
            let dayStart = calendar.startOfDay(for: log.startTime)
            sleepByDay[dayStart, default: 0] += log.durationMinutes ?? 0
        }

        return Array(sleepByDay.values)
    }

    private func calculateFeedingIntervals(_ logs: [FeedingLog]) -> [Double] {
        let sorted = logs.sorted { $0.timestamp < $1.timestamp }
        var intervals: [Double] = []

        for i in 1..<sorted.count {
            let interval = sorted[i].timestamp.timeIntervalSince(sorted[i-1].timestamp) / 60.0
            if interval > 0 && interval < 480 { // Between 0 and 8 hours
                intervals.append(interval)
            }
        }

        return intervals
    }

    private func expectedSleepForAge(_ ageInDays: Int) -> Double {
        // Return expected sleep in hours
        switch ageInDays {
        case 0...30: return 16
        case 31...90: return 15
        case 91...180: return 14
        case 181...365: return 13
        default: return 12
        }
    }
}

// MARK: - Array Extension
extension Array where Element == Int {
    var average: Int? {
        guard !isEmpty else { return nil }
        return reduce(0, +) / count
    }
}

extension Array where Element == Double {
    var average: Double? {
        guard !isEmpty else { return nil }
        return reduce(0, +) / Double(count)
    }
}
