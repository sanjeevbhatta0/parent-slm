//
//  OnboardingView.swift
//  NurtureLocal
//
//  First-time user onboarding experience
//

import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme

    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "heart.circle.fill",
            iconColor: Color(red: 0.56, green: 0.69, blue: 0.60),
            title: "Welcome to NurtureLocal",
            subtitle: "Your privacy-first AI parenting assistant",
            description: "Track feedings, sleep, and diapers while getting personalized AI guidance - all without your data ever leaving your device."
        ),
        OnboardingPage(
            icon: "cpu.fill",
            iconColor: Color(red: 0.67, green: 0.60, blue: 0.82),
            title: "100% On-Device AI",
            subtitle: "Expert in your pocket",
            description: "Our advanced AI runs entirely on your iPhone. Ask questions at 2 AM without worrying about privacy or internet connection."
        ),
        OnboardingPage(
            icon: "chart.xyaxis.line",
            iconColor: Color(red: 0.53, green: 0.73, blue: 0.87),
            title: "Smart Pattern Detection",
            subtitle: "Insights that matter",
            description: "Our Pattern Whisperer analyzes your baby's data to find trends and provide actionable insights for better care."
        ),
        OnboardingPage(
            icon: "lock.shield.fill",
            iconColor: Color(red: 0.93, green: 0.78, blue: 0.47),
            title: "Your Data Stays Yours",
            subtitle: "Privacy by design",
            description: "All data is stored locally on your device. We never upload, sell, or share your baby's information. Ever."
        )
    ]

    var body: some View {
        ZStack {
            AnimatedGradientBackground()

            VStack(spacing: 0) {
                // Skip button
                HStack {
                    Spacer()
                    Button("Skip") {
                        completeOnboarding()
                    }
                    .font(NurtureTypography.subheadline)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    .padding()
                }

                // Page content
                TabView(selection: $currentPage) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        OnboardingPageView(page: pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // Page indicators
                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { index in
                        Circle()
                            .fill(currentPage == index ? NurtureColors.sageFallback : NurtureColors.sageFallback.opacity(0.3))
                            .frame(width: 8, height: 8)
                            .animation(.spring(response: 0.3), value: currentPage)
                    }
                }
                .padding(.vertical, 20)

                // Action button
                Button {
                    if currentPage < pages.count - 1 {
                        withAnimation(.spring(response: 0.5)) {
                            currentPage += 1
                        }
                    } else {
                        completeOnboarding()
                    }
                } label: {
                    Text(currentPage < pages.count - 1 ? "Continue" : "Get Started")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
    }

    private func completeOnboarding() {
        withAnimation(.spring(response: 0.5)) {
            appState.completeOnboarding()
        }
    }
}

// MARK: - Onboarding Page Model
struct OnboardingPage {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let description: String
}

// MARK: - Onboarding Page View
struct OnboardingPageView: View {
    let page: OnboardingPage
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Icon
            ZStack {
                Circle()
                    .fill(page.iconColor.opacity(0.2))
                    .frame(width: 120, height: 120)

                Circle()
                    .fill(page.iconColor.opacity(0.1))
                    .frame(width: 160, height: 160)

                Image(systemName: page.icon)
                    .font(.system(size: 50))
                    .foregroundColor(page.iconColor)
            }

            // Text content
            VStack(spacing: 16) {
                Text(page.title)
                    .font(NurtureTypography.title)
                    .foregroundColor(NurtureColors.text(for: colorScheme))
                    .multilineTextAlignment(.center)

                Text(page.subtitle)
                    .font(NurtureTypography.headline)
                    .foregroundColor(page.iconColor)
                    .multilineTextAlignment(.center)

                Text(page.description)
                    .font(NurtureTypography.body)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()
            Spacer()
        }
    }
}

// MARK: - Add Baby View
struct AddBabyView: View {
    let isInitialSetup: Bool

    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) var dismiss

    @State private var name = ""
    @State private var dateOfBirth = Date()
    @State private var gender: Gender?
    @State private var showDatePicker = false

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 32) {
                        // Header
                        VStack(spacing: 16) {
                            ZStack {
                                Circle()
                                    .fill(NurtureColors.sageFallback.opacity(0.2))
                                    .frame(width: 100, height: 100)

                                Image(systemName: "heart.fill")
                                    .font(.system(size: 40))
                                    .foregroundColor(NurtureColors.sageFallback)
                            }

                            Text(isInitialSetup ? "Add Your Baby" : "Add Another Baby")
                                .font(NurtureTypography.title)
                                .foregroundColor(NurtureColors.text(for: colorScheme))

                            Text("Tell us about your little one")
                                .font(NurtureTypography.body)
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        }
                        .padding(.top, 40)

                        // Form
                        VStack(spacing: 24) {
                            // Name
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Baby's Name")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                TextField("Enter name", text: $name)
                                    .font(NurtureTypography.body)
                                    .padding(16)
                                    .background(NurtureColors.cardBackground(for: colorScheme))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            }

                            // Date of Birth
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Date of Birth")
                                    .font(NurtureTypography.headline)
                                    .foregroundColor(NurtureColors.text(for: colorScheme))

                                DatePicker(
                                    "Date of Birth",
                                    selection: $dateOfBirth,
                                    in: ...Date(),
                                    displayedComponents: .date
                                )
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(NurtureColors.cardBackground(for: colorScheme))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }

                            // Gender (Optional)
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Gender")
                                        .font(NurtureTypography.headline)
                                        .foregroundColor(NurtureColors.text(for: colorScheme))

                                    Text("(Optional)")
                                        .font(NurtureTypography.caption)
                                        .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                                }

                                HStack(spacing: 12) {
                                    ForEach(Gender.allCases, id: \.self) { g in
                                        Button {
                                            gender = gender == g ? nil : g
                                        } label: {
                                            Text(g.rawValue)
                                                .font(NurtureTypography.subheadline)
                                                .foregroundColor(NurtureColors.text(for: colorScheme))
                                                .padding(.horizontal, 16)
                                                .padding(.vertical, 10)
                                                .background(
                                                    gender == g
                                                        ? NurtureColors.sageFallback.opacity(0.2)
                                                        : NurtureColors.cardBackground(for: colorScheme)
                                                )
                                                .clipShape(Capsule())
                                                .overlay {
                                                    if gender == g {
                                                        Capsule()
                                                            .stroke(NurtureColors.sageFallback, lineWidth: 2)
                                                    }
                                                }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 24)

                        // Save Button
                        Button {
                            saveBaby()
                        } label: {
                            Text("Continue")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .padding(.horizontal, 24)
                        .padding(.top, 16)

                        Spacer(minLength: 40)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isInitialSetup {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        }
    }

    private func saveBaby() {
        let baby = Baby(
            name: name.trimmingCharacters(in: .whitespaces),
            dateOfBirth: dateOfBirth,
            gender: gender
        )

        modelContext.insert(baby)
        appState.currentBaby = baby

        if !isInitialSetup {
            dismiss()
        }
    }
}

#Preview("Onboarding") {
    OnboardingView()
        .environmentObject(AppState())
}

#Preview("Add Baby") {
    AddBabyView(isInitialSetup: true)
        .environmentObject(AppState())
        .modelContainer(for: Baby.self, inMemory: true)
}
