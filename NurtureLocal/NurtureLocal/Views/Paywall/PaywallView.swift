//
//  PaywallView.swift
//  NurtureLocal
//
//  Beautiful subscription paywall styled with Liquid Glass aesthetic
//

import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss

    @State private var selectedPlan: PlanOption = .monthly
    @State private var isProcessing = false
    @State private var showError = false
    @State private var errorMessage = ""

    enum PlanOption {
        case monthly, yearly
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Background
                AnimatedGradientBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 32) {
                        // Hero Section
                        heroSection

                        // Plan Selection
                        planSelectionSection

                        // Features List
                        featuresSection

                        // Subscribe Button
                        subscribeButton

                        // Terms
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
                        Task {
                            await restorePurchases()
                        }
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
        }
    }

    // MARK: - Hero Section
    private var heroSection: some View {
        VStack(spacing: 16) {
            // Icon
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

    // MARK: - Plan Selection
    private var planSelectionSection: some View {
        HStack(spacing: 16) {
            // Monthly Plan
            PlanCard(
                title: "Monthly",
                price: "$9.99",
                period: "/month",
                isSelected: selectedPlan == .monthly,
                badge: nil
            ) {
                withAnimation(.spring(response: 0.3)) {
                    selectedPlan = .monthly
                }
            }

            // Yearly Plan
            PlanCard(
                title: "Yearly",
                price: "$99.99",
                period: "/year",
                isSelected: selectedPlan == .yearly,
                badge: "Save 17%"
            ) {
                withAnimation(.spring(response: 0.3)) {
                    selectedPlan = .yearly
                }
            }
        }
    }

    // MARK: - Features Section
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Everything in Pro")
                .font(NurtureTypography.headline)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            VStack(spacing: 12) {
                FeatureRow(icon: "bubble.left.and.bubble.right.fill", title: "Unlimited AI Questions", description: "Ask your parenting expert anytime")
                FeatureRow(icon: "wand.and.stars", title: "Pattern Whisperer", description: "AI-powered insights from your baby's data")
                FeatureRow(icon: "chart.xyaxis.line", title: "Advanced Analytics", description: "Detailed charts and trend analysis")
                FeatureRow(icon: "icloud.fill", title: "Cloud Sync", description: "Share with co-parents and caregivers")
                FeatureRow(icon: "bell.badge.fill", title: "Smart Reminders", description: "Personalized feeding & sleep alerts")
            }
            .padding(20)
            .liquidGlass(cornerRadius: 20)
        }
    }

    // MARK: - Subscribe Button
    private var subscribeButton: some View {
        Button {
            Task {
                await subscribe()
            }
        } label: {
            HStack {
                if isProcessing {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("Start Pro - \(selectedPlan == .monthly ? "$9.99/mo" : "$99.99/yr")")
                        .font(NurtureTypography.buttonText)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                LinearGradient(
                    colors: [NurtureColors.sageFallback, NurtureColors.sageFallback.opacity(0.8)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: NurtureColors.sageFallback.opacity(0.3), radius: 10, y: 5)
        }
        .disabled(isProcessing)
    }

    // MARK: - Terms Section
    private var termsSection: some View {
        VStack(spacing: 8) {
            Text("Cancel anytime. Subscription auto-renews.")
                .font(NurtureTypography.caption)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

            HStack(spacing: 16) {
                Button("Terms of Service") {
                    // Open terms
                }
                .font(NurtureTypography.caption)

                Button("Privacy Policy") {
                    // Open privacy
                }
                .font(NurtureTypography.caption)
            }
            .foregroundColor(NurtureColors.sageFallback)
        }
    }

    // MARK: - Actions
    private func subscribe() async {
        isProcessing = true
        defer { isProcessing = false }

        do {
            if selectedPlan == .monthly {
                try await subscriptionManager.purchaseProMonthly()
            } else {
                try await subscriptionManager.purchaseProYearly()
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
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
            }
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}

// MARK: - Plan Card
struct PlanCard: View {
    let title: String
    let price: String
    let period: String
    let isSelected: Bool
    let badge: String?
    let action: () -> Void

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                if let badge = badge {
                    Text(badge)
                        .font(NurtureTypography.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(NurtureColors.milestoneGold)
                        .clipShape(Capsule())
                } else {
                    Spacer()
                        .frame(height: 20)
                }

                Text(title)
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                HStack(alignment: .bottom, spacing: 2) {
                    Text(price)
                        .font(NurtureTypography.title2)
                        .foregroundColor(NurtureColors.text(for: colorScheme))

                    Text(period)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        .padding(.bottom, 2)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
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

#Preview {
    PaywallView()
        .environmentObject(SubscriptionManager())
}
