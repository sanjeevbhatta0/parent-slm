//
//  UserProfile.swift
//  NurtureLocal
//
//  User profile and subscription management
//

import Foundation
import SwiftData

@Model
final class UserProfile {
    @Attribute(.unique) var id: UUID
    var email: String?
    var displayName: String?
    var subscriptionTier: SubscriptionTier
    var subscriptionExpiresAt: Date?
    var stripeCustomerId: String?
    var aiQuestionsUsedToday: Int
    var lastQuestionResetDate: Date
    var prefersDarkMode: Bool?
    var notificationsEnabled: Bool
    var feedingReminders: Bool
    var sleepReminders: Bool
    var createdAt: Date
    var updatedAt: Date

    // Computed
    var isProUser: Bool {
        guard subscriptionTier == .pro else { return false }
        guard let expiresAt = subscriptionExpiresAt else { return false }
        return expiresAt > Date()
    }

    var remainingAIQuestions: Int {
        if isProUser { return Int.max }
        let limit = SubscriptionTier.free.aiQuestionLimit
        return max(0, limit - aiQuestionsUsedToday)
    }

    var canAskAIQuestion: Bool {
        isProUser || remainingAIQuestions > 0
    }

    init(
        id: UUID = UUID(),
        email: String? = nil,
        displayName: String? = nil,
        subscriptionTier: SubscriptionTier = .free,
        notificationsEnabled: Bool = true,
        feedingReminders: Bool = true,
        sleepReminders: Bool = true
    ) {
        self.id = id
        self.email = email
        self.displayName = displayName
        self.subscriptionTier = subscriptionTier
        self.aiQuestionsUsedToday = 0
        self.lastQuestionResetDate = Date()
        self.notificationsEnabled = notificationsEnabled
        self.feedingReminders = feedingReminders
        self.sleepReminders = sleepReminders
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    func useAIQuestion() {
        resetDailyQuestionsIfNeeded()
        aiQuestionsUsedToday += 1
        updatedAt = Date()
    }

    func resetDailyQuestionsIfNeeded() {
        let calendar = Calendar.current
        if !calendar.isDateInToday(lastQuestionResetDate) {
            aiQuestionsUsedToday = 0
            lastQuestionResetDate = Date()
        }
    }

    func upgradeToProWithStripe(customerId: String, expiresAt: Date) {
        self.stripeCustomerId = customerId
        self.subscriptionTier = .pro
        self.subscriptionExpiresAt = expiresAt
        self.updatedAt = Date()
    }

    func cancelSubscription() {
        self.subscriptionTier = .free
        self.updatedAt = Date()
    }
}

// MARK: - Subscription Tiers
enum SubscriptionTier: String, Codable, CaseIterable {
    case free = "Free"
    case pro = "Pro"

    var displayName: String {
        switch self {
        case .free: return "Free Plan"
        case .pro: return "Pro Plan"
        }
    }

    var price: String {
        switch self {
        case .free: return "Free"
        case .pro: return "$9.99/mo"
        }
    }

    var aiQuestionLimit: Int {
        switch self {
        case .free: return 5
        case .pro: return Int.max
        }
    }

    var features: [SubscriptionFeature] {
        switch self {
        case .free:
            return [
                .init(name: "Basic logging", included: true),
                .init(name: "5 AI questions/day", included: true),
                .init(name: "Basic charts", included: true),
                .init(name: "Unlimited AI questions", included: false),
                .init(name: "Pattern Whisperer", included: false),
                .init(name: "Cloud sync", included: false)
            ]
        case .pro:
            return [
                .init(name: "Basic logging", included: true),
                .init(name: "Unlimited AI questions", included: true),
                .init(name: "Advanced analytics", included: true),
                .init(name: "Pattern Whisperer AI", included: true),
                .init(name: "Cloud sync for co-parents", included: true),
                .init(name: "Priority support", included: true)
            ]
        }
    }
}

struct SubscriptionFeature: Identifiable {
    let id = UUID()
    let name: String
    let included: Bool
}
