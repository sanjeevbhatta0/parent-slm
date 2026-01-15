//
//  SettingsView.swift
//  NurtureLocal
//
//  App settings and profile management
//

import SwiftUI
import SwiftData

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext

    @Query private var babies: [Baby]
    @Query private var userProfiles: [UserProfile]

    @State private var showAddBaby = false
    @State private var showExportData = false
    @State private var showDeleteConfirmation = false

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                List {
                    // Baby Profiles Section
                    Section {
                        ForEach(babies) { baby in
                            BabyProfileRow(baby: baby, isSelected: baby.id == appState.currentBaby?.id) {
                                appState.currentBaby = baby
                            }
                        }

                        Button {
                            showAddBaby = true
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundColor(NurtureColors.sageFallback)
                                Text("Add Baby")
                                    .foregroundColor(NurtureColors.sageFallback)
                            }
                        }
                    } header: {
                        Text("Baby Profiles")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))

                    // Subscription Section
                    Section {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(subscriptionManager.currentTier.displayName)
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                if subscriptionManager.isPro {
                                    Text("Active subscription")
                                        .font(NurtureTypography.caption)
                                        .foregroundColor(NurtureColors.diaperGreen)
                                } else {
                                    Text("\(subscriptionManager.aiQuestionsRemaining) AI questions remaining today")
                                        .font(NurtureTypography.caption)
                                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                                }
                            }

                            Spacer()

                            if subscriptionManager.isPro {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundColor(NurtureColors.milestoneGold)
                            }
                        }

                        if !subscriptionManager.isPro {
                            Button {
                                subscriptionManager.showPaywall = true
                            } label: {
                                HStack {
                                    Image(systemName: "sparkles")
                                        .foregroundColor(NurtureColors.milestoneGold)
                                    Text("Upgrade to Pro")
                                        .foregroundColor(NurtureColors.text(for: colorScheme))
                                    Spacer()
                                    Text("$9.99/mo")
                                        .font(NurtureTypography.caption)
                                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                                }
                            }
                        }

                        Button {
                            Task {
                                try? await subscriptionManager.restorePurchases()
                            }
                        } label: {
                            Text("Restore Purchases")
                                .foregroundColor(NurtureColors.sageFallback)
                        }
                    } header: {
                        Text("Subscription")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))

                    // AI Model Section
                    Section {
                        HStack {
                            Text("Model")
                            Spacer()
                            Text(MLManager.shared.modelInfo.name)
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        }

                        HStack {
                            Text("Quantization")
                            Spacer()
                            Text(MLManager.shared.modelInfo.quantization)
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        }

                        HStack {
                            Text("Status")
                            Spacer()
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(MLManager.shared.isModelLoaded ? NurtureColors.diaperGreen : NurtureColors.healthRed)
                                    .frame(width: 8, height: 8)
                                Text(MLManager.shared.isModelLoaded ? "Loaded" : "Not Loaded")
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }

                        if MLManager.shared.isModelLoaded {
                            HStack {
                                Text("Memory Usage")
                                Spacer()
                                Text("\(MLManager.shared.modelInfo.memoryUsageMB) MB")
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }
                    } header: {
                        Text("On-Device AI")
                    } footer: {
                        Text("All AI processing happens on your device. Your data never leaves your phone.")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))

                    // Appearance Section
                    Section {
                        Picker("Appearance", selection: Binding(
                            get: { appState.colorScheme ?? .none },
                            set: { appState.colorScheme = $0 == .none ? nil : $0 }
                        )) {
                            Text("System").tag(ColorScheme?.none)
                            Text("Light").tag(ColorScheme?.some(.light))
                            Text("Dark").tag(ColorScheme?.some(.dark))
                        }
                    } header: {
                        Text("Appearance")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))

                    // Data Section
                    Section {
                        Button {
                            showExportData = true
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.up")
                                Text("Export Data")
                            }
                            .foregroundColor(NurtureColors.text(for: colorScheme))
                        }

                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            HStack {
                                Image(systemName: "trash")
                                Text("Delete All Data")
                            }
                        }
                    } header: {
                        Text("Data")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))

                    // About Section
                    Section {
                        HStack {
                            Text("Version")
                            Spacer()
                            Text("1.0.0")
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        }

                        Link(destination: URL(string: "https://nurturelocal.app/privacy")!) {
                            HStack {
                                Text("Privacy Policy")
                                    .foregroundColor(NurtureColors.text(for: colorScheme))
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }

                        Link(destination: URL(string: "https://nurturelocal.app/terms")!) {
                            HStack {
                                Text("Terms of Service")
                                    .foregroundColor(NurtureColors.text(for: colorScheme))
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }

                        Link(destination: URL(string: "mailto:support@nurturelocal.app")!) {
                            HStack {
                                Text("Contact Support")
                                    .foregroundColor(NurtureColors.text(for: colorScheme))
                                Spacer()
                                Image(systemName: "envelope")
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }
                    } header: {
                        Text("About")
                    }
                    .listRowBackground(NurtureColors.cardBackground(for: colorScheme))
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showAddBaby) {
                AddBabyView(isInitialSetup: false)
            }
            .sheet(isPresented: $subscriptionManager.showPaywall) {
                PaywallView()
            }
            .alert("Delete All Data?", isPresented: $showDeleteConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    deleteAllData()
                }
            } message: {
                Text("This will permanently delete all your baby's logs and cannot be undone.")
            }
        }
    }

    private func deleteAllData() {
        // Delete all data - in production would need more careful handling
    }
}

// MARK: - Baby Profile Row
struct BabyProfileRow: View {
    let baby: Baby
    let isSelected: Bool
    let onSelect: () -> Void

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                // Avatar
                Circle()
                    .fill(NurtureColors.sageFallback.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .overlay {
                        Text(String(baby.name.prefix(1)))
                            .font(NurtureTypography.headline)
                            .foregroundColor(NurtureColors.sageFallback)
                    }

                // Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(baby.name)
                        .font(NurtureTypography.headline)
                        .foregroundColor(NurtureColors.text(for: colorScheme))

                    Text(baby.ageDescription)
                        .font(NurtureTypography.caption)
                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(NurtureColors.sageFallback)
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
        .modelContainer(for: [Baby.self, UserProfile.self], inMemory: true)
}
