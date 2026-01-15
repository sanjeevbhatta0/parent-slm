//
//  UserProfile.swift
//  NurtureLocal
//
//  User profile and subscription management
//  Uses StoreKit 2 for on-device subscription handling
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
    var subscriptionProductId: String?
    var isLifetimePurchase: Bool
    var aiQuestionsUsedToday: Int
    var lastQuestionResetDate: Date
    var prefersDarkMode: Bool?
    var notificationsEnabled: Bool
    var feedingReminders: Bool
    var sleepReminders: Bool
    var createdAt: Date
    var updatedAt: Date

    // Computed properties
    var isProUser: Bool {
        if isLifetimePurchase { return true }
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

    var subscriptionStatusText: String {
        if isLifetimePurchase {
            return "Pro Lifetime"
        } else if isProUser, let expiresAt = subscriptionExpiresAt {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "Pro (renews \(formatter.string(from: expiresAt)))"
        } else {
            return "Free Plan"
        }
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
        self.subscriptionExpiresAt = nil
        self.subscriptionProductId = nil
        self.isLifetimePurchase = false
        self.aiQuestionsUsedToday = 0
        self.lastQuestionResetDate = Date()
        self.notificationsEnabled = notificationsEnabled
        self.feedingReminders = feedingReminders
        self.sleepReminders = sleepReminders
        self.createdAt = Date()
        self.updatedAt = Date()
    }

    // MARK: - AI Questions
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

    // MARK: - Subscription Management
    func upgradeToPro(expiresAt: Date, productId: String? = nil) {
        self.subscriptionTier = .pro
        self.subscriptionExpiresAt = expiresAt
        self.subscriptionProductId = productId
        self.isLifetimePurchase = false
        self.updatedAt = Date()
    }

    func upgradeToLifetime() {
        self.subscriptionTier = .pro
        self.subscriptionExpiresAt = nil
        self.subscriptionProductId = "com.nurturelocal.pro.lifetime"
        self.isLifetimePurchase = true
        self.updatedAt = Date()
    }

    func cancelSubscription() {
        self.subscriptionTier = .free
        self.subscriptionExpiresAt = nil
        self.subscriptionProductId = nil
        // Don't reset isLifetimePurchase - lifetime is forever
        self.updatedAt = Date()
    }

    func checkSubscriptionExpiry() {
        if !isLifetimePurchase, let expiresAt = subscriptionExpiresAt {
            if expiresAt < Date() {
                // Subscription has expired
                cancelSubscription()
            }
        }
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
                .init(name: "Basic logging", included: true, icon: "list.bullet"),
                .init(name: "5 AI questions/day", included: true, icon: "bubble.left"),
                .init(name: "Basic charts", included: true, icon: "chart.bar"),
                .init(name: "Unlimited AI questions", included: false, icon: "bubble.left.and.bubble.right"),
                .init(name: "Pattern Whisperer", included: false, icon: "wand.and.stars"),
                .init(name: "Advanced analytics", included: false, icon: "chart.xyaxis.line")
            ]
        case .pro:
            return [
                .init(name: "Unlimited logging", included: true, icon: "list.bullet"),
                .init(name: "Unlimited AI questions", included: true, icon: "bubble.left.and.bubble.right"),
                .init(name: "Advanced analytics", included: true, icon: "chart.xyaxis.line"),
                .init(name: "Pattern Whisperer AI", included: true, icon: "wand.and.stars"),
                .init(name: "Smart reminders", included: true, icon: "bell.badge"),
                .init(name: "100% on-device privacy", included: true, icon: "lock.shield")
            ]
        }
    }
}

struct SubscriptionFeature: Identifiable {
    let id = UUID()
    let name: String
    let included: Bool
    let icon: String
}
