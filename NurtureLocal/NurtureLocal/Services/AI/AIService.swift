//
//  AIService.swift
//  NurtureLocal
//
//  High-level AI service that coordinates ML inference with data context
//  Supports both AI-powered chat and algorithmic pattern analysis
//

import Foundation
import SwiftData
import Combine

/// AIService provides high-level AI functionality with RAG (Retrieval Augmented Generation)
@MainActor
final class AIService: ObservableObject {
    // MARK: - Dependencies
    private let mlManager: MLManager
    private let patternAnalyzer = PatternAnalyzer()
    private var modelContext: ModelContext?

    // MARK: - Published State
    @Published private(set) var isReady: Bool = false
    @Published private(set) var isProcessing: Bool = false
    @Published private(set) var isModelAvailable: Bool = false
    @Published var currentResponse: String = ""

    // MARK: - Initialization
    init(mlManager: MLManager = .shared) {
        self.mlManager = mlManager
        self.isModelAvailable = mlManager.isModelAvailable
    }

    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    // MARK: - Model Management
    func loadModel() async throws {
        try await mlManager.loadModel()
        isReady = mlManager.isModelLoaded
        isModelAvailable = mlManager.isModelAvailable
    }

    func unloadModel() {
        mlManager.unloadModel()
        isReady = false
    }

    var loadingProgress: Double {
        mlManager.loadingProgress
    }

    var loadingStatus: String {
        mlManager.loadingStatus
    }

    var modelInfo: ModelInfo? {
        mlManager.modelInfo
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
    /// Analyzes patterns using local algorithmic analysis
    /// Does not require the AI model to be loaded
    func analyzePatterns(for baby: Baby, days: Int = 7) async throws -> PatternAnalysisResult {
        guard let modelContext = modelContext else {
            throw AIServiceError.contextNotConfigured
        }

        isProcessing = true
        defer { isProcessing = false }

        // Fetch logs for analysis
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: -days, to: Date())!

        let sleepDescriptor = FetchDescriptor<SleepLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.startTime >= startDate
            },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )

        let feedingDescriptor = FetchDescriptor<FeedingLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.timestamp >= startDate
            },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        let diaperDescriptor = FetchDescriptor<DiaperLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.timestamp >= startDate
            },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )

        let sleepLogs = try modelContext.fetch(sleepDescriptor)
        let feedingLogs = try modelContext.fetch(feedingDescriptor)
        let diaperLogs = try modelContext.fetch(diaperDescriptor)

        // Perform algorithmic analysis (no AI needed)
        let analysisResult = patternAnalyzer.analyze(
            baby: baby,
            sleepLogs: sleepLogs,
            feedingLogs: feedingLogs,
            diaperLogs: diaperLogs,
            days: days
        )

        return PatternAnalysisResult(
            summary: analysisResult.summary,
            sleepPatterns: analysisResult.sleepPatterns.map { pattern in
                PatternInsight(
                    category: .sleep,
                    title: pattern.type.rawValue,
                    description: pattern.description,
                    recommendation: pattern.recommendation,
                    severity: .info,
                    confidence: pattern.confidence
                )
            },
            feedingPatterns: analysisResult.feedingPatterns.map { pattern in
                PatternInsight(
                    category: .feeding,
                    title: pattern.type.rawValue,
                    description: pattern.description,
                    recommendation: pattern.recommendation,
                    severity: .info,
                    confidence: pattern.confidence
                )
            },
            alerts: analysisResult.alerts.map { alert in
                PatternAlert(
                    severity: AlertSeverity(rawValue: alert.severity.rawValue) ?? .info,
                    title: alert.title,
                    description: alert.description,
                    action: alert.action
                )
            },
            correlations: analysisResult.correlations.map { correlation in
                PatternCorrelation(
                    factor1: correlation.factor1,
                    factor2: correlation.factor2,
                    relationship: correlation.relationship,
                    strength: correlation.strength
                )
            },
            generatedAt: analysisResult.generatedAt,
            dataRangeDays: days
        )
    }

    /// AI-enhanced pattern analysis using the LLM
    /// Requires model to be loaded
    func aiEnhancedAnalysis(for baby: Baby) async throws -> String {
        guard isReady else {
            throw AIServiceError.modelNotReady
        }

        isProcessing = true
        defer { isProcessing = false }

        // First get algorithmic analysis
        let basicAnalysis = try await analyzePatterns(for: baby)

        // Then enhance with AI interpretation
        let prompt = """
        Based on this pattern analysis data, provide additional personalized insights and recommendations:

        \(basicAnalysis.summary)

        Please provide:
        1. Any additional patterns you notice
        2. Specific actionable recommendations
        3. Reassurance about what's going well
        """

        var responseText = ""
        _ = try await mlManager.generate(prompt: prompt, context: nil) { token in
            responseText += token
        }

        return responseText
    }

    // MARK: - Context Building (RAG)
    private func buildContext(for baby: Baby) async throws -> ChatContext {
        guard let modelContext = modelContext else {
            throw AIServiceError.contextNotConfigured
        }

        let calendar = Calendar.current
        let last24Hours = calendar.date(byAdding: .hour, value: -24, to: Date())!

        // Fetch recent logs
        let feedingDescriptor = FetchDescriptor<FeedingLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.timestamp >= last24Hours
            },
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        let feedingLogs = try modelContext.fetch(feedingDescriptor)

        let sleepDescriptor = FetchDescriptor<SleepLog>(
            predicate: #Predicate { log in
                log.baby?.id == baby.id && log.startTime >= last24Hours
            },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )
        let sleepLogs = try modelContext.fetch(sleepDescriptor)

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
        let sleepDurations = sleep.compactMap { $0.durationMinutes }
        if !sleepDurations.isEmpty {
            let avgSleep = sleepDurations.reduce(0, +) / sleepDurations.count
            if avgSleep < 30 {
                patterns.append("Short naps observed (avg \(avgSleep) min)")
            } else if avgSleep >= 45 {
                patterns.append("Good nap duration (avg \(avgSleep) min)")
            }
        }

        // Feeding pattern
        if feeding.count > 10 {
            patterns.append("Frequent feeding today (\(feeding.count) times in 24h)")
        } else if feeding.count < 4 && !feeding.isEmpty {
            patterns.append("Fewer feedings than usual (\(feeding.count) in 24h)")
        } else if feeding.count >= 6 && feeding.count <= 10 {
            patterns.append("Normal feeding frequency (\(feeding.count) in 24h)")
        }

        // Diaper output
        let wetCount = diaper.filter { $0.type == .wet || $0.type == .both }.count
        if wetCount < 4 {
            patterns.append("Fewer wet diapers than expected (\(wetCount) in 24h) - monitor hydration")
        } else if wetCount >= 6 {
            patterns.append("Good hydration (\(wetCount) wet diapers)")
        }

        return patterns
    }
}

// MARK: - Pattern Analysis Result Types
struct PatternAnalysisResult {
    let summary: String
    let sleepPatterns: [PatternInsight]
    let feedingPatterns: [PatternInsight]
    let alerts: [PatternAlert]
    let correlations: [PatternCorrelation]
    let generatedAt: Date
    let dataRangeDays: Int

    var allPatterns: [PatternInsight] {
        sleepPatterns + feedingPatterns
    }

    var hasAlerts: Bool {
        !alerts.isEmpty
    }

    var concernAlerts: [PatternAlert] {
        alerts.filter { $0.severity == .concern }
    }
}

struct PatternInsight: Identifiable {
    let id = UUID()
    let category: InsightCategory
    let title: String
    let description: String
    let recommendation: String?
    let severity: InsightSeverity
    let confidence: Double
}

struct PatternAlert: Identifiable {
    let id = UUID()
    let severity: AlertSeverity
    let title: String
    let description: String
    let action: String?
}

struct PatternCorrelation: Identifiable {
    let id = UUID()
    let factor1: String
    let factor2: String
    let relationship: String
    let strength: Double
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

    var color: String {
        switch self {
        case .sleep: return "purple"
        case .feeding: return "blue"
        case .diaper: return "green"
        case .development: return "orange"
        case .general: return "gray"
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

enum AlertSeverity: String {
    case info = "Info"
    case attention = "Attention"
    case concern = "Concern"

    var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .attention: return "exclamationmark.triangle.fill"
        case .concern: return "exclamationmark.circle.fill"
        }
    }
}

// MARK: - Errors
enum AIServiceError: LocalizedError {
    case modelNotReady
    case contextNotConfigured
    case analysisFailed(String)
    case insufficientData

    var errorDescription: String? {
        switch self {
        case .modelNotReady:
            return "The AI model is not ready. Please wait for it to load."
        case .contextNotConfigured:
            return "AI service not configured with data context."
        case .analysisFailed(let reason):
            return "Failed to analyze patterns: \(reason)"
        case .insufficientData:
            return "Not enough data to perform analysis. Log more activities first."
        }
    }
}
