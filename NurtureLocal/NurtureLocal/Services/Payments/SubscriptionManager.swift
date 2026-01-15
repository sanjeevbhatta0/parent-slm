//
//  SubscriptionManager.swift
//  NurtureLocal
//
//  Manages subscription state and entitlements using StoreKit 2
//  100% on-device - no backend required
//

import Foundation
import SwiftData
import Combine
import StoreKit

@MainActor
final class SubscriptionManager: ObservableObject {
    // MARK: - Published State
    @Published private(set) var currentTier: SubscriptionTier = .free
    @Published private(set) var aiQuestionsRemaining: Int = 5
    @Published private(set) var isLoading = false
    @Published private(set) var subscriptionStatus: SubscriptionStatus = .none
    @Published var showPaywall = false
    @Published var errorMessage: String?

    // MARK: - Dependencies
    private let storeKit = StoreKitManager.shared
    private var userProfile: UserProfile?
    private var modelContext: ModelContext?
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Configuration
    private let freeQuestionLimit = 5

    // MARK: - Initialization
    init() {
        loadCachedState()
        setupStoreKitObserver()
    }

    func configure(with modelContext: ModelContext) {
        self.modelContext = modelContext
        Task {
            await loadUserProfile()
            await syncWithStoreKit()
        }
    }

    // MARK: - StoreKit Observer
    private func setupStoreKitObserver() {
        // Observe StoreKit purchase changes
        storeKit.$purchasedProductIDs
            .receive(on: DispatchQueue.main)
            .sink { [weak self] purchasedIDs in
                Task { @MainActor in
                    await self?.handlePurchaseUpdate(purchasedIDs: purchasedIDs)
                }
            }
            .store(in: &cancellables)

        storeKit.$isLoading
            .assign(to: &$isLoading)

        storeKit.$errorMessage
            .assign(to: &$errorMessage)
    }

    private func handlePurchaseUpdate(purchasedIDs: Set<String>) async {
        if !purchasedIDs.isEmpty {
            currentTier = .pro
            subscriptionStatus = await storeKit.subscriptionStatus()

            // Update UserProfile
            if let expirationDate = extractExpirationDate(from: subscriptionStatus) {
                userProfile?.upgradeToPro(expiresAt: expirationDate)
            } else if case .lifetime = subscriptionStatus {
                userProfile?.upgradeToLifetime()
            }
        } else {
            currentTier = .free
            subscriptionStatus = .none
            userProfile?.cancelSubscription()
        }

        if let profile = userProfile {
            updateState(from: profile)
        }

        saveState()
    }

    private func extractExpirationDate(from status: SubscriptionStatus) -> Date? {
        if case .active(let expiresAt, _) = status {
            return expiresAt
        }
        return nil
    }

    // MARK: - State Management
    private func loadCachedState() {
        currentTier = UserDefaults.standard.string(forKey: "subscriptionTier")
            .flatMap { SubscriptionTier(rawValue: $0) } ?? .free
        aiQuestionsRemaining = UserDefaults.standard.integer(forKey: "aiQuestionsRemaining")

        if aiQuestionsRemaining == 0 && currentTier == .free {
            aiQuestionsRemaining = freeQuestionLimit
        }
    }

    private func saveState() {
        UserDefaults.standard.set(currentTier.rawValue, forKey: "subscriptionTier")
        UserDefaults.standard.set(aiQuestionsRemaining, forKey: "aiQuestionsRemaining")
    }

    private func loadUserProfile() async {
        guard let modelContext = modelContext else { return }

        let descriptor = FetchDescriptor<UserProfile>()
        if let profile = try? modelContext.fetch(descriptor).first {
            userProfile = profile
            profile.resetDailyQuestionsIfNeeded()
            updateState(from: profile)
        } else {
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
        saveState()
    }

    private func syncWithStoreKit() async {
        await storeKit.updatePurchasedProducts()
        subscriptionStatus = await storeKit.subscriptionStatus()

        if storeKit.isPro {
            currentTier = .pro
        }
    }

    // MARK: - Entitlements
    var isPro: Bool {
        currentTier == .pro || storeKit.isPro
    }

    var canUseAI: Bool {
        isPro || aiQuestionsRemaining > 0
    }

    var canUsePatternWhisperer: Bool {
        isPro
    }

    var canUseAdvancedAnalytics: Bool {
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
            saveState()
        }

        try? modelContext?.save()
    }

    func checkAndShowPaywallIfNeeded() -> Bool {
        if !canUseAI {
            showPaywall = true
            return true
        }
        return false
    }

    // MARK: - Purchase Flow (StoreKit 2)
    var products: [Product] {
        storeKit.products
    }

    func purchase(_ product: Product) async throws {
        _ = try await storeKit.purchase(product)
    }

    func purchaseMonthly() async throws {
        guard let product = storeKit.product(for: .proMonthly) else {
            throw SubscriptionError.productNotFound
        }
        try await purchase(product)
    }

    func purchaseYearly() async throws {
        guard let product = storeKit.product(for: .proYearly) else {
            throw SubscriptionError.productNotFound
        }
        try await purchase(product)
    }

    func purchaseLifetime() async throws {
        guard let product = storeKit.product(for: .lifetime) else {
            throw SubscriptionError.productNotFound
        }
        try await purchase(product)
    }

    // MARK: - Restore Purchases
    func restorePurchases() async throws {
        try await storeKit.restorePurchases()
    }

    // MARK: - Manage Subscriptions
    func manageSubscriptions() async {
        await storeKit.manageSubscriptions()
    }

    // MARK: - Daily Reset
    func checkDailyReset() {
        userProfile?.resetDailyQuestionsIfNeeded()
        if let profile = userProfile {
            updateState(from: profile)
        }
    }
}

// MARK: - Subscription Errors
enum SubscriptionError: LocalizedError {
    case productNotFound
    case purchaseFailed

    var errorDescription: String? {
        switch self {
        case .productNotFound:
            return "Product not available. Please try again later."
        case .purchaseFailed:
            return "Purchase failed. Please try again."
        }
    }
}

// MARK: - Paywall Trigger Points
extension SubscriptionManager {
    enum PaywallTrigger: String {
        case aiQuestionLimit = "ai_question_limit"
        case patternWhisperer = "pattern_whisperer"
        case advancedAnalytics = "advanced_analytics"

        var title: String {
            switch self {
            case .aiQuestionLimit:
                return "Unlock Unlimited AI Questions"
            case .patternWhisperer:
                return "Unlock Pattern Whisperer"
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
            case .advancedAnalytics:
                return "Get detailed charts, trends, and comparisons to track your baby's development."
            }
        }

        var icon: String {
            switch self {
            case .aiQuestionLimit:
                return "bubble.left.and.bubble.right.fill"
            case .patternWhisperer:
                return "wand.and.stars"
            case .advancedAnalytics:
                return "chart.xyaxis.line"
            }
        }
    }

    func triggerPaywall(for trigger: PaywallTrigger) {
        showPaywall = true
    }
}
