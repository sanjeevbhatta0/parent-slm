//
//  StripeService.swift
//  NurtureLocal
//
//  Stripe integration for subscription management using PaymentSheet
//

import Foundation
import Combine
// In production: import StripePaymentSheet

/// StripeService handles all payment-related operations
@MainActor
final class StripeService: ObservableObject {
    // MARK: - Singleton
    static let shared = StripeService()

    // MARK: - Configuration
    private let publishableKey = "pk_test_..." // Replace with actual key
    private let merchantDisplayName = "NurtureLocal"
    private let backendURL = URL(string: "https://api.nurturelocal.app")!

    // MARK: - Published State
    @Published private(set) var isLoading = false
    @Published private(set) var paymentSheetReady = false
    @Published private(set) var lastError: StripeError?

    // MARK: - Payment State
    private var paymentIntentClientSecret: String?
    private var ephemeralKeySecret: String?
    private var customerId: String?

    // In production: private var paymentSheet: PaymentSheet?

    // MARK: - Product Configuration
    struct ProductConfig {
        static let proMonthly = StripeProduct(
            id: "price_pro_monthly",
            name: "Pro Plan",
            description: "Unlimited AI, Advanced Analytics, Cloud Sync",
            price: 999, // cents
            interval: .month,
            currency: "usd"
        )

        static let proYearly = StripeProduct(
            id: "price_pro_yearly",
            name: "Pro Plan (Annual)",
            description: "Save 17% with annual billing",
            price: 9999, // cents ($99.99/year = $8.33/month)
            interval: .year,
            currency: "usd"
        )
    }

    // MARK: - Initialization
    private init() {
        // Configure Stripe SDK
        // In production: StripeAPI.defaultPublishableKey = publishableKey
    }

    // MARK: - Payment Sheet Setup
    func preparePaymentSheet(for product: StripeProduct) async throws {
        guard !isLoading else { return }

        isLoading = true
        paymentSheetReady = false
        lastError = nil

        defer { isLoading = false }

        do {
            // 1. Create or retrieve customer
            let customerResponse = try await createOrRetrieveCustomer()
            customerId = customerResponse.customerId

            // 2. Create ephemeral key
            let ephemeralKey = try await createEphemeralKey(customerId: customerResponse.customerId)
            ephemeralKeySecret = ephemeralKey.secret

            // 3. Create subscription with PaymentIntent
            let subscriptionResponse = try await createSubscription(
                customerId: customerResponse.customerId,
                priceId: product.id
            )
            paymentIntentClientSecret = subscriptionResponse.clientSecret

            // 4. Configure PaymentSheet
            configurePaymentSheet(
                paymentIntentClientSecret: subscriptionResponse.clientSecret,
                ephemeralKeySecret: ephemeralKey.secret,
                customerId: customerResponse.customerId
            )

            paymentSheetReady = true

        } catch {
            lastError = .setupFailed(error.localizedDescription)
            throw error
        }
    }

    private func configurePaymentSheet(
        paymentIntentClientSecret: String,
        ephemeralKeySecret: String,
        customerId: String
    ) {
        // In production:
        /*
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = merchantDisplayName
        configuration.customer = .init(id: customerId, ephemeralKeySecret: ephemeralKeySecret)
        configuration.allowsDelayedPaymentMethods = false
        configuration.applePay = .init(merchantId: "merchant.com.nurturelocal", merchantCountryCode: "US")
        configuration.primaryButtonColor = UIColor(NurtureColors.sageFallback)
        configuration.appearance = createAppearance()

        paymentSheet = PaymentSheet(
            paymentIntentClientSecret: paymentIntentClientSecret,
            configuration: configuration
        )
        */
    }

    /*
    private func createAppearance() -> PaymentSheet.Appearance {
        var appearance = PaymentSheet.Appearance()
        appearance.cornerRadius = 16
        appearance.colors.primary = UIColor(NurtureColors.sageFallback)
        appearance.colors.background = UIColor.systemBackground
        appearance.colors.componentBackground = UIColor.secondarySystemBackground
        appearance.colors.componentBorder = UIColor.separator
        appearance.colors.componentDivider = UIColor.separator
        appearance.colors.text = UIColor.label
        appearance.colors.textSecondary = UIColor.secondaryLabel
        appearance.colors.placeholderText = UIColor.tertiaryLabel
        appearance.colors.icon = UIColor(NurtureColors.sageFallback)
        appearance.font.base = UIFont.systemFont(ofSize: 16, weight: .regular).withDesign(.rounded)!
        return appearance
    }
    */

    // MARK: - Present Payment Sheet
    func presentPaymentSheet() async -> PaymentResult {
        guard paymentSheetReady else {
            return .failed(.notReady)
        }

        // In production, this would present the actual PaymentSheet
        /*
        guard let paymentSheet = paymentSheet else {
            return .failed(.notReady)
        }

        let result = await paymentSheet.present(from: UIViewController)
        switch result {
        case .completed:
            return .completed
        case .canceled:
            return .canceled
        case .failed(let error):
            return .failed(.paymentFailed(error.localizedDescription))
        }
        */

        // Placeholder for development
        return .completed
    }

    // MARK: - API Calls
    private func createOrRetrieveCustomer() async throws -> CustomerResponse {
        // In production, call your backend API
        let request = try makeRequest(
            path: "/v1/customers",
            method: "POST",
            body: ["app_user_id": UUID().uuidString]
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        return try JSONDecoder().decode(CustomerResponse.self, from: data)
    }

    private func createEphemeralKey(customerId: String) async throws -> EphemeralKeyResponse {
        let request = try makeRequest(
            path: "/v1/ephemeral_keys",
            method: "POST",
            body: ["customer_id": customerId]
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        return try JSONDecoder().decode(EphemeralKeyResponse.self, from: data)
    }

    private func createSubscription(customerId: String, priceId: String) async throws -> SubscriptionResponse {
        let request = try makeRequest(
            path: "/v1/subscriptions",
            method: "POST",
            body: [
                "customer_id": customerId,
                "price_id": priceId
            ]
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        return try JSONDecoder().decode(SubscriptionResponse.self, from: data)
    }

    // MARK: - Subscription Management
    func cancelSubscription(subscriptionId: String) async throws {
        let request = try makeRequest(
            path: "/v1/subscriptions/\(subscriptionId)/cancel",
            method: "POST",
            body: nil
        )

        let (_, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
    }

    func getSubscriptionStatus() async throws -> SubscriptionStatus {
        guard let customerId = customerId else {
            return .none
        }

        let request = try makeRequest(
            path: "/v1/subscriptions/status",
            method: "GET",
            body: ["customer_id": customerId]
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        try validateResponse(response)
        let statusResponse = try JSONDecoder().decode(SubscriptionStatusResponse.self, from: data)
        return statusResponse.status
    }

    // MARK: - Helper Methods
    private func makeRequest(path: String, method: String, body: [String: Any]?) throws -> URLRequest {
        var request = URLRequest(url: backendURL.appendingPathComponent(path))
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Add auth token if available
        // request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")

        if let body = body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        return request
    }

    private func validateResponse(_ response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw StripeError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw StripeError.httpError(httpResponse.statusCode)
        }
    }
}

// MARK: - Supporting Types
struct StripeProduct: Identifiable {
    let id: String
    let name: String
    let description: String
    let price: Int // in cents
    let interval: BillingInterval
    let currency: String

    var formattedPrice: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.uppercased()
        let amount = Double(price) / 100.0
        return formatter.string(from: NSNumber(value: amount)) ?? "$\(amount)"
    }

    var intervalDescription: String {
        switch interval {
        case .month: return "per month"
        case .year: return "per year"
        case .week: return "per week"
        }
    }
}

enum BillingInterval: String, Codable {
    case week
    case month
    case year
}

enum PaymentResult {
    case completed
    case canceled
    case failed(StripeError)
}

enum SubscriptionStatus: String, Codable {
    case active
    case pastDue = "past_due"
    case canceled
    case trialing
    case none
}

// MARK: - API Response Types
struct CustomerResponse: Codable {
    let customerId: String

    enum CodingKeys: String, CodingKey {
        case customerId = "customer_id"
    }
}

struct EphemeralKeyResponse: Codable {
    let secret: String
}

struct SubscriptionResponse: Codable {
    let subscriptionId: String
    let clientSecret: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case subscriptionId = "subscription_id"
        case clientSecret = "client_secret"
        case status
    }
}

struct SubscriptionStatusResponse: Codable {
    let status: SubscriptionStatus
}

// MARK: - Errors
enum StripeError: LocalizedError {
    case notReady
    case setupFailed(String)
    case paymentFailed(String)
    case invalidResponse
    case httpError(Int)
    case canceled

    var errorDescription: String? {
        switch self {
        case .notReady:
            return "Payment system is not ready. Please try again."
        case .setupFailed(let reason):
            return "Failed to set up payment: \(reason)"
        case .paymentFailed(let reason):
            return "Payment failed: \(reason)"
        case .invalidResponse:
            return "Invalid response from server."
        case .httpError(let code):
            return "Server error: \(code)"
        case .canceled:
            return "Payment was canceled."
        }
    }
}
