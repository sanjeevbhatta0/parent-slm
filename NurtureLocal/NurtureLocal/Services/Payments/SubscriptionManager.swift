//
//  SubscriptionManager.swift
//  NurtureLocal
//
//  Manages subscription state and entitlements
//

import Foundation
import SwiftData
import Combine

@MainActor
final class SubscriptionManager: ObservableObject {
    // MARK: - Published State
    @Published private(set) var currentTier: SubscriptionTier = .free
    @Published private(set) var aiQuestionsRemaining: Int = 5
    @Published private(set) var isLoading = false
    @Published var showPaywall = false

    // MARK: - Private
    private let stripeService = StripeService.shared
    private var userProfile: UserProfile?
    private var modelContext: ModelContext?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Configuration
    private let freeQuestionLimit = 5

    // MARK: - Initialization
    init() {
        loadCachedState()
    }

    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
        Task {
            await loadUserProfile()
        }
    }

    // MARK: - State Management
    private func loadCachedState() {
        // Load from UserDefaults for quick startup
        currentTier = UserDefaults.standard.string(forKey: "subscriptionTier")
            .flatMap { SubscriptionTier(rawValue: $0) } ?? .free
        aiQuestionsRemaining = UserDefaults.standard.integer(forKey: "aiQuestionsRemaining")

        if aiQuestionsRemaining == 0 && currentTier == .free {
            aiQuestionsRemaining = freeQuestionLimit
        }
    }

    private func loadUserProfile() async {
        guard let modelContext = modelContext else { return }

        let descriptor = FetchDescriptor<UserProfile>()
        if let profile = try? modelContext.fetch(descriptor).first {
            userProfile = profile
            profile.resetDailyQuestionsIfNeeded()
            updateState(from: profile)
        } else {
            // Create new profile
            let newProfile = UserProfile()
            modelContext.insert(newProfile)
            try? modelContext.save()
            userProfile = newProfile
            updateState(from: newProfile)
        }
    }

    private func updateState(from profile: UserProfile) {
        currentTier = profile.subscriptionTier
        aiQuestionsRemaining = profile.remainingAIQuestions

        // Cache to UserDefaults
        UserDefaults.standard.set(currentTier.rawValue, forKey: "subscriptionTier")
        UserDefaults.standard.set(aiQuestionsRemaining, forKey: "aiQuestionsRemaining")
    }

    // MARK: - Entitlements
    var isPro: Bool {
        currentTier == .pro
    }

    var canUseAI: Bool {
        isPro || aiQuestionsRemaining > 0
    }

    var canUsePatternWhisperer: Bool {
        isPro
    }

    var canUseCloudSync: Bool {
        isPro
    }

    func useAIQuestion() {
        guard canUseAI else { return }

        userProfile?.useAIQuestion()
        if let profile = userProfile {
            updateState(from: profile)
        }

        if !isPro {
            aiQuestionsRemaining = max(0, aiQuestionsRemaining - 1)
            UserDefaults.standard.set(aiQuestionsRemaining, forKey: "aiQuestionsRemaining")
        }
    }

    func checkAndShowPaywallIfNeeded() -> Bool {
        if !canUseAI {
            showPaywall = true
            return true
        }
        return false
    }

    // MARK: - Purchase Flow
    func purchaseProMonthly() async throws {
        try await purchase(product: StripeService.ProductConfig.proMonthly)
    }

    func purchaseProYearly() async throws {
        try await purchase(product: StripeService.ProductConfig.proYearly)
    }

    private func purchase(product: StripeProduct) async throws {
        isLoading = true
        defer { isLoading = false }

        // Prepare payment sheet
        try await stripeService.preparePaymentSheet(for: product)

        // Present and handle result
        let result = await stripeService.presentPaymentSheet()

        switch result {
        case .completed:
            await handleSuccessfulPurchase()
        case .canceled:
            break
        case .failed(let error):
            throw error
        }
    }

    private func handleSuccessfulPurchase() async {
        // Update local state optimistically
        currentTier = .pro

        // Update UserProfile
        let expirationDate = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()
        userProfile?.upgradeToProWithStripe(
            customerId: "cus_xxx", // Would come from actual response
            expiresAt: expirationDate
        )

        if let profile = userProfile {
            updateState(from: profile)
        }

        // Sync with backend
        await syncSubscriptionStatus()
    }

    // MARK: - Subscription Management
    func restorePurchases() async throws {
        isLoading = true
        defer { isLoading = false }

        let status = try await stripeService.getSubscriptionStatus()

        switch status {
        case .active, .trialing:
            currentTier = .pro
            let expirationDate = Calendar.current.date(byAdding: .month, value: 1, to: Date()) ?? Date()
            userProfile?.upgradeToProWithStripe(customerId: "", expiresAt: expirationDate)
        case .pastDue, .canceled, .none:
            currentTier = .free
            userProfile?.cancelSubscription()
        }

        if let profile = userProfile {
            updateState(from: profile)
        }
    }

    func cancelSubscription() async throws {
        isLoading = true
        defer { isLoading = false }

        // In production, call Stripe to cancel
        // try await stripeService.cancelSubscription(subscriptionId: "sub_xxx")

        currentTier = .free
        userProfile?.cancelSubscription()

        if let profile = userProfile {
            updateState(from: profile)
        }
    }

    private func syncSubscriptionStatus() async {
        do {
            let status = try await stripeService.getSubscriptionStatus()
            switch status {
            case .active, .trialing:
                currentTier = .pro
            case .pastDue, .canceled, .none:
                currentTier = .free
            }
        } catch {
            // Silently fail - use cached state
        }
    }

    // MARK: - Daily Reset
    func checkDailyReset() {
        userProfile?.resetDailyQuestionsIfNeeded()
        if let profile = userProfile {
            updateState(from: profile)
        }
    }
}

// MARK: - Paywall Trigger Points
extension SubscriptionManager {
    enum PaywallTrigger: String {
        case aiQuestionLimit = "ai_question_limit"
        case patternWhisperer = "pattern_whisperer"
        case cloudSync = "cloud_sync"
        case advancedAnalytics = "advanced_analytics"

        var title: String {
            switch self {
            case .aiQuestionLimit:
                return "Unlock Unlimited AI Questions"
            case .patternWhisperer:
                return "Unlock Pattern Whisperer"
            case .cloudSync:
                return "Unlock Cloud Sync"
            case .advancedAnalytics:
                return "Unlock Advanced Analytics"
            }
        }

        var description: String {
            switch self {
            case .aiQuestionLimit:
                return "You've used all your free AI questions for today. Upgrade to Pro for unlimited access to your personal parenting expert."
            case .patternWhisperer:
                return "Pattern Whisperer analyzes your baby's data to find hidden patterns and provide actionable insights."
            case .cloudSync:
                return "Share your baby's logs with co-parents and caregivers securely in the cloud."
            case .advancedAnalytics:
                return "Get detailed charts, trends, and comparisons to track your baby's development."
            }
        }
    }

    func triggerPaywall(for trigger: PaywallTrigger) {
        // Analytics tracking would go here
        showPaywall = true
    }
}
