//
//  StoreKitManager.swift
//  NurtureLocal
//
//  On-device In-App Purchase manager using StoreKit 2
//  No backend required - all transactions handled by Apple
//

import Foundation
import StoreKit

/// StoreKitManager handles all In-App Purchase operations entirely on-device
/// using StoreKit 2's modern async/await API
@MainActor
final class StoreKitManager: ObservableObject {
    // MARK: - Singleton
    static let shared = StoreKitManager()

    // MARK: - Product Identifiers
    enum ProductID: String, CaseIterable {
        case proMonthly = "com.nurturelocal.pro.monthly"
        case proYearly = "com.nurturelocal.pro.yearly"
        case lifetime = "com.nurturelocal.pro.lifetime"

        var displayName: String {
            switch self {
            case .proMonthly: return "Pro Monthly"
            case .proYearly: return "Pro Yearly"
            case .lifetime: return "Pro Lifetime"
            }
        }

        var isSubscription: Bool {
            self != .lifetime
        }
    }

    // MARK: - Published State
    @Published private(set) var products: [Product] = []
    @Published private(set) var purchasedProductIDs: Set<String> = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    // MARK: - Entitlements
    var isPro: Bool {
        !purchasedProductIDs.isEmpty
    }

    var hasActiveSubscription: Bool {
        purchasedProductIDs.contains(ProductID.proMonthly.rawValue) ||
        purchasedProductIDs.contains(ProductID.proYearly.rawValue)
    }

    var hasLifetime: Bool {
        purchasedProductIDs.contains(ProductID.lifetime.rawValue)
    }

    // MARK: - Private
    private var updateListenerTask: Task<Void, Error>?
    private var transactionListener: Task<Void, Never>?

    // MARK: - Initialization
    private init() {
        startTransactionListener()
        Task {
            await loadProducts()
            await updatePurchasedProducts()
        }
    }

    deinit {
        updateListenerTask?.cancel()
        transactionListener?.cancel()
    }

    // MARK: - Transaction Listener
    /// Listens for transactions that occur outside the app (family sharing, renewals, etc.)
    private func startTransactionListener() {
        transactionListener = Task.detached { [weak self] in
            for await result in Transaction.updates {
                await self?.handleTransactionUpdate(result)
            }
        }
    }

    private func handleTransactionUpdate(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            return
        }

        if transaction.revocationDate == nil {
            await transaction.finish()
            await updatePurchasedProducts()
        } else {
            // Transaction was revoked (refund, family sharing removed, etc.)
            await updatePurchasedProducts()
        }
    }

    // MARK: - Load Products
    func loadProducts() async {
        isLoading = true
        errorMessage = nil

        do {
            let productIDs = ProductID.allCases.map { $0.rawValue }
            let storeProducts = try await Product.products(for: productIDs)

            // Sort: Monthly first, then Yearly, then Lifetime
            products = storeProducts.sorted { p1, p2 in
                let order: [String: Int] = [
                    ProductID.proMonthly.rawValue: 0,
                    ProductID.proYearly.rawValue: 1,
                    ProductID.lifetime.rawValue: 2
                ]
                return (order[p1.id] ?? 99) < (order[p2.id] ?? 99)
            }

            isLoading = false
        } catch {
            errorMessage = "Failed to load products: \(error.localizedDescription)"
            isLoading = false
        }
    }

    // MARK: - Update Purchased Products
    func updatePurchasedProducts() async {
        var purchased: Set<String> = []

        // Check for active subscriptions
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else {
                continue
            }

            // Check if subscription is still active
            if transaction.revocationDate == nil {
                purchased.insert(transaction.productID)
            }
        }

        purchasedProductIDs = purchased
    }

    // MARK: - Purchase
    func purchase(_ product: Product) async throws -> StoreKit.Transaction? {
        isLoading = true
        errorMessage = nil

        do {
            let result = try await product.purchase()

            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    throw PurchaseError.verificationFailed
                }

                await transaction.finish()
                await updatePurchasedProducts()
                isLoading = false
                return transaction

            case .userCancelled:
                isLoading = false
                return nil

            case .pending:
                isLoading = false
                throw PurchaseError.pending

            @unknown default:
                isLoading = false
                throw PurchaseError.unknown
            }
        } catch {
            isLoading = false
            if let purchaseError = error as? PurchaseError {
                errorMessage = purchaseError.localizedDescription
            } else {
                errorMessage = error.localizedDescription
            }
            throw error
        }
    }

    // MARK: - Restore Purchases
    func restorePurchases() async throws {
        isLoading = true
        errorMessage = nil

        do {
            try await AppStore.sync()
            await updatePurchasedProducts()
            isLoading = false

            if purchasedProductIDs.isEmpty {
                throw PurchaseError.noPurchasesToRestore
            }
        } catch {
            isLoading = false
            if let purchaseError = error as? PurchaseError {
                errorMessage = purchaseError.localizedDescription
            } else {
                errorMessage = error.localizedDescription
            }
            throw error
        }
    }

    // MARK: - Subscription Management
    func manageSubscriptions() async {
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            do {
                try await AppStore.showManageSubscriptions(in: windowScene)
            } catch {
                errorMessage = "Could not open subscription management"
            }
        }
    }

    // MARK: - Get Product by ID
    func product(for productID: ProductID) -> Product? {
        products.first { $0.id == productID.rawValue }
    }

    // MARK: - Subscription Status
    func subscriptionStatus() async -> SubscriptionStatus {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else {
                continue
            }

            if transaction.productID == ProductID.lifetime.rawValue {
                return .lifetime
            }

            if let expirationDate = transaction.expirationDate {
                if expirationDate > Date() {
                    return .active(expiresAt: expirationDate, productID: transaction.productID)
                } else {
                    return .expired
                }
            }
        }

        return .none
    }
}

// MARK: - Purchase Errors
enum PurchaseError: LocalizedError {
    case verificationFailed
    case pending
    case unknown
    case noPurchasesToRestore

    var errorDescription: String? {
        switch self {
        case .verificationFailed:
            return "Purchase verification failed. Please try again."
        case .pending:
            return "Purchase is pending approval (Ask to Buy or payment pending)."
        case .unknown:
            return "An unknown error occurred. Please try again."
        case .noPurchasesToRestore:
            return "No previous purchases found to restore."
        }
    }
}

// MARK: - Subscription Status
enum SubscriptionStatus: Equatable {
    case none
    case active(expiresAt: Date, productID: String)
    case expired
    case lifetime

    var isActive: Bool {
        switch self {
        case .active, .lifetime:
            return true
        case .none, .expired:
            return false
        }
    }

    var displayText: String {
        switch self {
        case .none:
            return "Free"
        case .active(let expiresAt, _):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "Pro (renews \(formatter.string(from: expiresAt)))"
        case .expired:
            return "Expired"
        case .lifetime:
            return "Pro Lifetime"
        }
    }
}

// MARK: - Product Extensions
extension Product {
    var formattedPrice: String {
        displayPrice
    }

    var periodText: String? {
        guard let subscription = subscription else { return nil }

        switch subscription.subscriptionPeriod.unit {
        case .day:
            return subscription.subscriptionPeriod.value == 1 ? "day" : "\(subscription.subscriptionPeriod.value) days"
        case .week:
            return subscription.subscriptionPeriod.value == 1 ? "week" : "\(subscription.subscriptionPeriod.value) weeks"
        case .month:
            return subscription.subscriptionPeriod.value == 1 ? "month" : "\(subscription.subscriptionPeriod.value) months"
        case .year:
            return subscription.subscriptionPeriod.value == 1 ? "year" : "\(subscription.subscriptionPeriod.value) years"
        @unknown default:
            return nil
        }
    }

    var subscriptionDescription: String {
        if let period = periodText {
            return "\(formattedPrice)/\(period)"
        }
        return formattedPrice
    }
}
