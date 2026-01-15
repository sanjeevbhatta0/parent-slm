//
//  AIService.swift
//  NurtureLocal
//
//  High-level AI service that coordinates ML inference with data context
//

import Foundation
import SwiftData
import Combine

/// AIService provides high-level AI functionality with RAG (Retrieval Augmented Generation)
@MainActor
final class AIService: ObservableObject {
    // MARK: - Dependencies
    private let mlManager: MLManager
    private var modelContext: ModelContext?

    // MARK: - Published State
    @Published private(set) var isReady: Bool = false
    @Published private(set) var isProcessing: Bool = false
    @Published var currentResponse: String = ""

    // MARK: - Initialization
    init(mlManager: MLManager = .shared) {
        self.mlManager = mlManager
    }

    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Model Management
    func loadModel() async throws {
        try await mlManager.loadModel()
        isReady = mlManager.isModelLoaded
    }

    var loadingProgress: Double {
        mlManager.loadingProgress
    }

    var loadingStatus: String {
        mlManager.loadingStatus
    }

    // MARK: - Chat with RAG
    func chat(
        message: String,
        baby: Baby,
        onToken: @escaping (String) -> Void
    ) async throws -> ChatMessage {
        guard isReady else {
            throw AIServiceError.modelNotReady
        }

        isProcessing = true
        currentResponse = ""
        defer { isProcessing = false }

        // Build context from recent logs (RAG)
        let context = try await buildContext(for: baby)

        // Generate response
        let result = try await mlManager.generate(
            prompt: message,
            context: context
        ) { token in
            Task { @MainActor in
                self.currentResponse += token
                onToken(token)
            }
        }

        // Create and return chat message
        let responseMessage = ChatMessage(
            baby: baby,
            role: .assistant,
            content: result.text,
            contextData: try? JSONEncoder().encode(context).base64EncodedString(),
            tokenCount: result.tokenCount,
            responseTimeMs: result.responseTimeMs
        )

        return responseMessage
    }

    func cancelGeneration() {
        mlManager.cancelGeneration()
        isProcessing = false
    }

    // MARK: - Pattern Analysis (Pattern Whisperer)
    func analyzePatterns(for baby: Baby) async throws -> PatternAnalysis {
        guard isReady else {
            throw AIServiceError.modelNotReady
        }

        isProcessing = true
        defer { isProcessing = false }

        // Get comprehensive data for analysis
        let analysisData = try await gatherAnalysisData(for: baby, days: 7)

        let analysisPrompt = """
        Analyze the following baby care data and identify patterns, trends, and insights.
        Focus on:
        1. Sleep patterns and quality trends
        2. Feeding patterns and any correlations with sleep
        3. Diaper output patterns (hydration indicators)
        4. Any concerning patterns that parents should be aware of
        5. Positive trends to celebrate

        Data:
        \(analysisData)

        Provide a concise summary with actionable insights.
        """

        var responseText = ""
        let result = try await mlManager.generate(prompt: analysisPrompt, context: nil) { token in
            responseText += token
        }

        // Parse the response into structured insights
        return PatternAnalysis(
            rawAnalysis: result.text,
            generatedAt: Date(),
            dataRangeHours: 168 // 7 days
        )
    }

    // MARK: - Context Building (RAG)
    private func buildContext(for baby: Baby) async throws -> ChatContext {
        guard let modelContext = modelContext else {
            throw AIServiceError.contextNotConfigured
        }

        let calendar = Calendar.current
        let last24Hours = calendar.date(byAdding: .hour, value: -24, to: Date())!

        // Fetch recent feeding logs
        let feedingDescriptor = FetchDescriptor<FeedingLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.timestamp >= last24Hours
            },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        let feedingLogs = try modelContext.fetch(feedingDescriptor)

        // Fetch recent sleep logs
        let sleepDescriptor = FetchDescriptor<SleepLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.startTime >= last24Hours
            },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )
        let sleepLogs = try modelContext.fetch(sleepDescriptor)

        // Fetch recent diaper logs
        let diaperDescriptor = FetchDescriptor<DiaperLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.timestamp >= last24Hours
            },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        let diaperLogs = try modelContext.fetch(diaperDescriptor)

        // Build summary
        let summary = ChatContext.Last24HoursSummary(
            totalFeedings: feedingLogs.count,
            totalFeedingAmount: feedingLogs.compactMap { $0.amountML }.reduce(0, +),
            lastFeedingTime: feedingLogs.first?.timestamp,
            totalSleepMinutes: sleepLogs.compactMap { $0.durationMinutes }.reduce(0, +),
            napCount: sleepLogs.filter { $0.sleepType != .nightSleep }.count,
            lastSleepTime: sleepLogs.first?.endTime,
            totalDiaperChanges: diaperLogs.count,
            wetDiapers: diaperLogs.filter { $0.type == .wet || $0.type == .both }.count,
            dirtyDiapers: diaperLogs.filter { $0.type == .dirty || $0.type == .both }.count
        )

        // Identify patterns
        let patterns = identifyRecentPatterns(
            feeding: feedingLogs,
            sleep: sleepLogs,
            diaper: diaperLogs
        )

        return ChatContext(
            babyName: baby.name,
            babyAgeDescription: baby.ageDescription,
            developmentalStage: baby.developmentalStage.rawValue,
            last24HoursSummary: summary,
            recentPatterns: patterns
        )
    }

    private func identifyRecentPatterns(
        feeding: [FeedingLog],
        sleep: [SleepLog],
        diaper: [DiaperLog]
    ) -> [String] {
        var patterns: [String] = []

        // Sleep pattern analysis
        let avgSleep = sleep.compactMap { $0.durationMinutes }.reduce(0, +) / max(sleep.count, 1)
        if avgSleep < 30 {
            patterns.append("Short naps observed (avg \(avgSleep) min)")
        }

        // Feeding pattern
        if feeding.count > 10 {
            patterns.append("Frequent feeding today (\(feeding.count) times in 24h)")
        } else if feeding.count < 4 && !feeding.isEmpty {
            patterns.append("Fewer feedings than usual (\(feeding.count) in 24h)")
        }

        // Diaper output
        let wetCount = diaper.filter { $0.type == .wet || $0.type == .both }.count
        if wetCount < 4 {
            patterns.append("Fewer wet diapers than expected (\(wetCount) in 24h) - monitor hydration")
        }

        return patterns
    }

    private func gatherAnalysisData(for baby: Baby, days: Int) async throws -> String {
        guard let modelContext = modelContext else {
            throw AIServiceError.contextNotConfigured
        }

        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -days, to: Date())!

        // Simplified data gathering - in production would be more comprehensive
        var analysisText = "Baby: \(baby.name), Age: \(baby.ageDescription)\n\n"

        // Fetch and summarize data by day
        for dayOffset in 0..<days {
            guard let dayStart = calendar.date(byAdding: .day, value: -dayOffset, to: calendar.startOfDay(for: Date())),
                  let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { continue }

            let feedingDescriptor = FetchDescriptor<FeedingLog>(
                predicate: #Predicate { log in
                    log.baby?.id == baby.id &&
                    log.timestamp >= dayStart &&
                    log.timestamp < dayEnd
                }
            )

            let sleepDescriptor = FetchDescriptor<SleepLog>(
                predicate: #Predicate { log in
                    log.baby?.id == baby.id &&
                    log.startTime >= dayStart &&
                    log.startTime < dayEnd
                }
            )

            let feedingCount = try modelContext.fetchCount(feedingDescriptor)
            let sleepLogs = try modelContext.fetch(sleepDescriptor)
            let totalSleep = sleepLogs.compactMap { $0.durationMinutes }.reduce(0, +)

            let formatter = DateFormatter()
            formatter.dateFormat = "MMM d"

            analysisText += "\(formatter.string(from: dayStart)): \(feedingCount) feedings, \(totalSleep/60)h \(totalSleep%60)m sleep\n"
        }

        return analysisText
    }
}

// MARK: - Supporting Types
struct PatternAnalysis {
    let rawAnalysis: String
    let generatedAt: Date
    let dataRangeHours: Int

    var insights: [PatternInsight] {
        // In production, parse the raw analysis into structured insights
        [
            PatternInsight(
                category: .sleep,
                title: "Sleep Pattern Detected",
                description: rawAnalysis,
                severity: .info
            )
        ]
    }
}

struct PatternInsight: Identifiable {
    let id = UUID()
    let category: InsightCategory
    let title: String
    let description: String
    let severity: InsightSeverity
}

enum InsightCategory: String {
    case sleep = "Sleep"
    case feeding = "Feeding"
    case diaper = "Diaper"
    case development = "Development"
    case general = "General"

    var icon: String {
        switch self {
        case .sleep: return "moon.zzz.fill"
        case .feeding: return "drop.fill"
        case .diaper: return "leaf.fill"
        case .development: return "star.fill"
        case .general: return "lightbulb.fill"
        }
    }
}

enum InsightSeverity: String {
    case info = "Info"
    case positive = "Positive"
    case attention = "Attention"
    case concern = "Concern"

    var color: String {
        switch self {
        case .info: return "blue"
        case .positive: return "green"
        case .attention: return "orange"
        case .concern: return "red"
        }
    }
}

enum AIServiceError: LocalizedError {
    case modelNotReady
    case contextNotConfigured
    case analysisFaile

    var errorDescription: String? {
        switch self {
        case .modelNotReady:
            return "The AI model is not ready. Please wait for it to load."
        case .contextNotConfigured:
            return "AI service not configured with data context."
        case .analysisFaile:
            return "Failed to analyze patterns."
        }
    }
}
