//
//  ModelSetupView.swift
//  NurtureLocal
//
//  First-time AI model download and setup view
//

import SwiftUI

struct ModelSetupView: View {
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) var dismiss
    @StateObject private var downloadManager = ModelDownloadManager.shared

    @State private var isDownloading = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var downloadComplete = false

    var onComplete: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                ScrollView {
                    VStack(spacing: 32) {
                        // Header
                        headerSection

                        // Status Section
                        statusSection

                        // Storage Info
                        storageInfoSection

                        // Download/Continue Button
                        actionButton

                        // Skip Option
                        if !isDownloading && !downloadComplete {
                            skipButton
                        }

                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if !isDownloading {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 24))
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                        }
                    }
                }
            }
            .alert("Download Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
            .interactiveDismissDisabled(isDownloading)
        }
    }

    // MARK: - Header Section
    private var headerSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [NurtureColors.sleepPurple.opacity(0.3), NurtureColors.sageFallback.opacity(0.3)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 100, height: 100)

                Image(systemName: "cpu.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NurtureColors.sleepPurple, NurtureColors.sageFallback],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            Text("Download AI Model")
                .font(NurtureTypography.title)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            Text("The AI parenting assistant runs 100% on your device for complete privacy. Download the model once to get started.")
                .font(NurtureTypography.body)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                .multilineTextAlignment(.center)
                .padding(.horizontal)
        }
    }

    // MARK: - Status Section
    private var statusSection: some View {
        VStack(spacing: 16) {
            if isDownloading {
                // Progress bar
                VStack(spacing: 12) {
                    ProgressView(value: downloadManager.downloadProgress)
                        .progressViewStyle(LinearProgressViewStyle())
                        .tint(NurtureColors.sageFallback)

                    HStack {
                        Text(downloadManager.downloadStatus.statusText)
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                        Spacer()

                        Text("\(Int(downloadManager.downloadProgress * 100))%")
                            .font(NurtureTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(NurtureColors.sageFallback)
                    }

                    if !downloadManager.downloadSpeed.isEmpty {
                        HStack {
                            Text(downloadManager.downloadSpeed)
                                .font(NurtureTypography.caption2)
                                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))

                            Spacer()

                            if !downloadManager.estimatedTimeRemaining.isEmpty {
                                Text("\(downloadManager.estimatedTimeRemaining) remaining")
                                    .font(NurtureTypography.caption2)
                                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                            }
                        }
                    }
                }
                .padding(20)
                .liquidGlass(cornerRadius: 16)
            } else if downloadComplete {
                // Success state
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(NurtureColors.diaperGreen)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Download Complete!")
                            .font(NurtureTypography.headline)
                            .foregroundColor(NurtureColors.text(for: colorScheme))

                        Text("Your AI assistant is ready to use.")
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }

                    Spacer()
                }
                .padding(20)
                .liquidGlass(cornerRadius: 16)
            } else if downloadManager.downloadStatus.canResume {
                // Resume state
                HStack(spacing: 12) {
                    Image(systemName: "arrow.clockwise.circle.fill")
                        .font(.system(size: 24))
                        .foregroundColor(NurtureColors.milestoneGold)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Download Paused")
                            .font(NurtureTypography.headline)
                            .foregroundColor(NurtureColors.text(for: colorScheme))

                        Text("Tap below to resume where you left off.")
                            .font(NurtureTypography.caption)
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }

                    Spacer()
                }
                .padding(20)
                .liquidGlass(cornerRadius: 16)
            }
        }
    }

    // MARK: - Storage Info
    private var storageInfoSection: some View {
        VStack(spacing: 16) {
            FeatureRow(
                icon: "internaldrive.fill",
                title: "Model Size",
                description: "~750 MB download"
            )

            FeatureRow(
                icon: "lock.shield.fill",
                title: "100% Private",
                description: "All AI processing stays on your device"
            )

            FeatureRow(
                icon: "wifi.slash",
                title: "Works Offline",
                description: "No internet needed after download"
            )
        }
        .padding(20)
        .liquidGlass(cornerRadius: 20)
    }

    // MARK: - Action Button
    private var actionButton: some View {
        Button {
            if downloadComplete {
                onComplete()
                dismiss()
            } else if isDownloading {
                cancelDownload()
            } else {
                startDownload()
            }
        } label: {
            HStack {
                if isDownloading {
                    Image(systemName: "xmark")
                    Text("Cancel Download")
                } else if downloadComplete {
                    Image(systemName: "checkmark")
                    Text("Continue to App")
                } else if downloadManager.downloadStatus.canResume {
                    Image(systemName: "arrow.clockwise")
                    Text("Resume Download")
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                    Text("Download AI Model")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PrimaryButtonStyle(
            color: isDownloading ? .red.opacity(0.8) : NurtureColors.sageFallback
        ))
    }

    // MARK: - Skip Button
    private var skipButton: some View {
        Button {
            dismiss()
        } label: {
            Text("Skip for Now")
                .font(NurtureTypography.subheadline)
                .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
        }
    }

    // MARK: - Actions
    private func startDownload() {
        isDownloading = true

        Task {
            do {
                try await downloadManager.downloadModelWithDelegate()
                downloadComplete = true
                isDownloading = false
            } catch {
                isDownloading = false
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func cancelDownload() {
        downloadManager.cancelDownload()
        isDownloading = false
    }
}

// MARK: - Download Status Extension
extension DownloadStatus {
    var statusText: String {
        switch self {
        case .notStarted: return "Ready to download"
        case .downloading: return "Downloading..."
        case .paused: return "Paused"
        case .completed: return "Complete"
        case .cancelled: return "Cancelled"
        case .failed(let error): return error.message
        }
    }
}

// MARK: - Primary Button Style with Color
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = NurtureColors.sageFallback

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NurtureTypography.buttonText)
            .foregroundColor(.white)
            .padding(.vertical, 18)
            .background(
                LinearGradient(
                    colors: [color, color.opacity(0.8)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: color.opacity(0.3), radius: 10, y: 5)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.3), value: configuration.isPressed)
    }
}

#Preview {
    ModelSetupView {
        print("Complete")
    }
}
