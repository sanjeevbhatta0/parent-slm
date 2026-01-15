//
//  PaywallView.swift
//  NurtureLocal
//
//  Beautiful subscription paywall using StoreKit 2 (100% on-device)
//

import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss

    @StateObject private var storeKit = StoreKitManager.shared
    @State private var selectedProduct: Product?
    @State private var isProcessing = false
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 32) {
                        heroSection
                        planSelectionSection
                        featuresSection
                        subscribeButton
                        termsSection
                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Restore") {
                        Task { await restorePurchases() }
                    }
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.sageFallback)
                }

                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }
                }
            }
            .alert("Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
            .onAppear {
                // Pre-select monthly plan
                if selectedProduct == nil {
                    selectedProduct = storeKit.product(for: .proMonthly)
                }
            }
        }
    }

    // MARK: - Hero Section
    private var heroSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NurtureColors.milestoneGold.opacity(0.3),
                                NurtureColors.sageFallback.opacity(0.3)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)

                Image(systemName: "sparkles")
                    .font(.system(size: 40))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NurtureColors.milestoneGold, NurtureColors.sageFallback],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            Text("Upgrade to Pro")
                .font(NurtureTypography.title)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            Text("Unlock the full power of your AI parenting assistant")
                .font(NurtureTypography.body)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
    }

    // MARK: - Plan Selection (StoreKit Products)
    private var planSelectionSection: some View {
        VStack(spacing: 12) {
            if storeKit.isLoading && storeKit.products.isEmpty {
                ProgressView("Loading plans...")
                    .padding()
            } else if storeKit.products.isEmpty {
                Text("Unable to load subscription options")
                    .font(NurtureTypography.body)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    .padding()

                Button("Retry") {
                    Task { await storeKit.loadProducts() }
                }
                .buttonStyle(SecondaryButtonStyle())
            } else {
                ForEach(storeKit.products, id: \.id) { product in
                    StoreKitPlanCard(
                        product: product,
                        isSelected: selectedProduct?.id == product.id,
                        badge: badgeFor(product)
                    ) {
                        withAnimation(.spring(response: 0.3)) {
                            selectedProduct = product
                        }
                    }
                }
            }
        }
    }

    private func badgeFor(_ product: Product) -> String? {
        switch product.id {
        case StoreKitManager.ProductID.proYearly.rawValue:
            return "Best Value"
        case StoreKitManager.ProductID.lifetime.rawValue:
            return "One Time"
        default:
            return nil
        }
    }

    // MARK: - Features Section
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Everything in Pro")
                .font(NurtureTypography.headline)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            VStack(spacing: 12) {
                FeatureRow(icon: "bubble.left.and.bubble.right.fill", title: "Unlimited AI Questions", description: "Ask your parenting expert anytime, even at 2 AM")
                FeatureRow(icon: "wand.and.stars", title: "Pattern Whisperer", description: "AI-powered insights from your baby's data")
                FeatureRow(icon: "chart.xyaxis.line", title: "Advanced Analytics", description: "Detailed charts and trend analysis")
                FeatureRow(icon: "cpu.fill", title: "100% On-Device AI", description: "Complete privacy - data never leaves your phone")
                FeatureRow(icon: "bell.badge.fill", title: "Smart Reminders", description: "Personalized feeding & sleep alerts")
            }
            .padding(20)
            .liquidGlass(cornerRadius: 20)
        }
    }

    // MARK: - Subscribe Button
    private var subscribeButton: some View {
        Button {
            Task { await subscribe() }
        } label: {
            HStack {
                if isProcessing {
                    ProgressView()
                        .tint(.white)
                } else if let product = selectedProduct {
                    Text("Continue - \(product.displayPrice)")
                        .font(NurtureTypography.buttonText)
                } else {
                    Text("Select a Plan")
                        .font(NurtureTypography.buttonText)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                LinearGradient(
                    colors: selectedProduct != nil
                        ? [NurtureColors.sageFallback, NurtureColors.sageFallback.opacity(0.8)]
                        : [Color.gray.opacity(0.5), Color.gray.opacity(0.3)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: NurtureColors.sageFallback.opacity(0.3), radius: 10, y: 5)
        }
        .disabled(isProcessing || selectedProduct == nil)
    }

    // MARK: - Terms Section
    private var termsSection: some View {
        VStack(spacing: 8) {
            if let product = selectedProduct, product.subscription != nil {
                Text("Cancel anytime. Subscription auto-renews.")
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }

            HStack(spacing: 16) {
                Link("Terms of Service", destination: URL(string: "https://apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    .font(NurtureTypography.caption)

                Link("Privacy Policy", destination: URL(string: "https://nurturelocal.app/privacy")!)
                    .font(NurtureTypography.caption)
            }
            .foregroundColor(NurtureColors.sageFallback)

            Text("Payment will be charged to your Apple ID account at the confirmation of purchase. Subscription automatically renews unless it is canceled at least 24 hours before the end of the current period.")
                .font(.system(size: 10))
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme).opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.top, 8)
        }
    }

    // MARK: - Actions
    private func subscribe() async {
        guard let product = selectedProduct else { return }

        isProcessing = true
        defer { isProcessing = false }

        do {
            try await subscriptionManager.purchase(product)
            if subscriptionManager.isPro {
                dismiss()
            }
        } catch {
            if case PurchaseError.pending = error {
                errorMessage = "Purchase is pending approval. You'll be notified when it completes."
            } else {
                errorMessage = error.localizedDescription
            }
            showError = true
        }
    }

    private func restorePurchases() async {
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await subscriptionManager.restorePurchases()
            if subscriptionManager.isPro {
                dismiss()
            } else {
                errorMessage = "No previous purchases found."
                showError = true
            }
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

// MARK: - StoreKit Plan Card
struct StoreKitPlanCard: View {
    let product: Product
    let isSelected: Bool
    let badge: String?
    let action: () -> Void

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(product.displayName)
                            .font(NurtureTypography.headline)
                            .foregroundColor(NurtureColors.text(for: colorScheme))

                        if let badge = badge {
                            Text(badge)
                                .font(NurtureTypography.caption2)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(NurtureColors.milestoneGold)
                                .clipShape(Capsule())
                        }
                    }

                    Text(product.description)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        .lineLimit(2)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice)
                        .font(NurtureTypography.title2)
                        .foregroundColor(NurtureColors.text(for: colorScheme))

                    if let period = product.periodText {
                        Text("/\(period)")
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }
                }

                // Selection indicator
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundColor(isSelected ? NurtureColors.sageFallback : NurtureColors.secondaryText(for: colorScheme).opacity(0.3))
                    .padding(.leading, 8)
            }
            .padding(16)
            .background {
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected
                        ? NurtureColors.sageFallback.opacity(0.1)
                        : NurtureColors.cardBackground(for: colorScheme)
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        isSelected ? NurtureColors.sageFallback : Color.clear,
                        lineWidth: 2
                    )
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Feature Row
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(NurtureColors.sageFallback)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NurtureTypography.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Text(description)
                    .font(NurtureTypography.caption)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(NurtureColors.diaperGreen)
        }
    }
}

// MARK: - Secondary Button Style
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NurtureTypography.buttonText)
            .foregroundColor(NurtureColors.sageFallback)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(NurtureColors.sageFallback.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

#Preview {
    PaywallView()
        .environmentObject(SubscriptionManager())
}
