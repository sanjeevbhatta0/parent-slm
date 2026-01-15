//
//  ChatMessage.swift
//  NurtureLocal
//
//  AI Chat message model
//

import Foundation
import SwiftData

@Model
final class ChatMessage {
    @Attribute(.unique) var id: UUID
    var baby: Baby?
    var role: MessageRole
    var content: String
    var timestamp: Date
    var contextData: String? // JSON string of context used for RAG
    var tokenCount: Int?
    var responseTimeMs: Int?

    var isUser: Bool {
        role == .user
    }

    var isAssistant: Bool {
        role == .assistant
    }

    var formattedTime: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: timestamp)
    }

    init(
        id: UUID = UUID(),
        baby: Baby? = nil,
        role: MessageRole,
        content: String,
        timestamp: Date = Date(),
        contextData: String? = nil,
        tokenCount: Int? = nil,
        responseTimeMs: Int? = nil
    ) {
        self.id = id
        self.baby = baby
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.contextData = contextData
        self.tokenCount = tokenCount
        self.responseTimeMs = responseTimeMs
    }
}

// MARK: - Message Roles
enum MessageRole: String, Codable {
    case system = "system"
    case user = "user"
    case assistant = "assistant"

    var displayName: String {
        switch self {
        case .system: return "System"
        case .user: return "You"
        case .assistant: return "Nurture AI"
        }
    }
}

// MARK: - Chat Context for RAG
struct ChatContext: Codable {
    let babyName: String
    let babyAgeDescription: String
    let developmentalStage: String
    let last24HoursSummary: Last24HoursSummary
    let recentPatterns: [String]

    struct Last24HoursSummary: Codable {
        let totalFeedings: Int
        let totalFeedingAmount: Double?
        let lastFeedingTime: Date?
        let totalSleepMinutes: Int
        let napCount: Int
        let lastSleepTime: Date?
        let totalDiaperChanges: Int
        let wetDiapers: Int
        let dirtyDiapers: Int
    }

    func toContextString() -> String {
        var context = """
        [BABY CONTEXT]
        Name: \(babyName)
        Age: \(babyAgeDescription)
        Developmental Stage: \(developmentalStage)

        [LAST 24 HOURS SUMMARY]
        """

        context += "\nFeedings: \(last24HoursSummary.totalFeedings) times"
        if let amount = last24HoursSummary.totalFeedingAmount, amount > 0 {
            context += " (\(Int(amount))ml total)"
        }
        if let lastFeeding = last24HoursSummary.lastFeedingTime {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .short
            context += "\nLast feeding: \(formatter.localizedString(for: lastFeeding, relativeTo: Date()))"
        }

        let sleepHours = last24HoursSummary.totalSleepMinutes / 60
        let sleepMins = last24HoursSummary.totalSleepMinutes % 60
        context += "\nTotal sleep: \(sleepHours)h \(sleepMins)m (\(last24HoursSummary.napCount) naps)"

        if let lastSleep = last24HoursSummary.lastSleepTime {
            let formatter = RelativeDateTimeFormatter()
            formatter.unitsStyle = .short
            context += "\nLast sleep ended: \(formatter.localizedString(for: lastSleep, relativeTo: Date()))"
        }

        context += "\nDiapers: \(last24HoursSummary.totalDiaperChanges) changes (\(last24HoursSummary.wetDiapers) wet, \(last24HoursSummary.dirtyDiapers) dirty)"

        if !recentPatterns.isEmpty {
            context += "\n\n[OBSERVED PATTERNS]"
            for pattern in recentPatterns {
                context += "\n- \(pattern)"
            }
        }

        return context
    }
}

// MARK: - Pre-defined Prompts
enum QuickPrompt: String, CaseIterable, Identifiable {
    case sleepAdvice = "How can I help my baby sleep better?"
    case feedingSchedule = "What's a good feeding schedule for my baby's age?"
    case developmentCheck = "Is my baby's development on track?"
    case fussiness = "My baby seems fussy. What could be causing it?"
    case napTransition = "When should I transition nap schedules?"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .sleepAdvice: return "moon.zzz.fill"
        case .feedingSchedule: return "clock.fill"
        case .developmentCheck: return "chart.line.uptrend.xyaxis"
        case .fussiness: return "face.dashed"
        case .napTransition: return "arrow.triangle.2.circlepath"
        }
    }
}
