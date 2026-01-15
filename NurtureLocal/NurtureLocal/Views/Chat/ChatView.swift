//
//  ChatView.swift
//  NurtureLocal
//
//  "The 2 AM Expert" - Local AI Chat Interface
//

import SwiftUI
import SwiftData

struct ChatView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \ChatMessage.timestamp) private var messages: [ChatMessage]

    @StateObject private var viewModel = ChatViewModel()
    @State private var inputText = ""
    @State private var showQuickPrompts = true
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedGradientBackground()

                VStack(spacing: 0) {
                    // Chat Messages
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 16) {
                                // Welcome message if empty
                                if filteredMessages.isEmpty && !viewModel.isGenerating {
                                    welcomeSection
                                }

                                // Quick prompts
                                if showQuickPrompts && filteredMessages.isEmpty {
                                    quickPromptsSection
                                }

                                // Messages
                                ForEach(filteredMessages) { message in
                                    ChatBubble(message: message)
                                        .id(message.id)
                                }

                                // Typing indicator
                                if viewModel.isGenerating {
                                    TypingIndicator()
                                        .id("typing")
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 20)
                        }
                        .onChange(of: filteredMessages.count) { _, _ in
                            scrollToBottom(proxy: proxy)
                        }
                        .onChange(of: viewModel.isGenerating) { _, _ in
                            scrollToBottom(proxy: proxy)
                        }
                    }

                    // AI questions remaining (for free users)
                    if !subscriptionManager.isPro {
                        questionsRemainingBanner
                    }

                    // Input Area
                    chatInputArea
                }
            }
            .navigationTitle("AI Expert")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button("Clear Chat", role: .destructive) {
                            clearChat()
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }
                }
            }
            .sheet(isPresented: $subscriptionManager.showPaywall) {
                PaywallView()
            }
            .onAppear {
                viewModel.configure(modelContext: modelContext, baby: appState.currentBaby)
            }
        }
    }

    private var filteredMessages: [ChatMessage] {
        guard let baby = appState.currentBaby else { return [] }
        return messages.filter { $0.baby?.id == baby.id }
    }

    // MARK: - Welcome Section
    private var welcomeSection: some View {
        VStack(spacing: 16) {
            // AI Avatar
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                NurtureColors.sageFallback.opacity(0.3),
                                NurtureColors.sleepPurple.opacity(0.3)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 80, height: 80)

                Image(systemName: "stethoscope")
                    .font(.system(size: 32))
                    .foregroundColor(NurtureColors.sageFallback)
            }

            VStack(spacing: 8) {
                Text("Hi, I'm Nurture")
                    .font(NurtureTypography.title2)
                    .foregroundColor(NurtureColors.text(for: colorScheme))

                Text("Your calm, evidence-based parenting assistant. I run entirely on your device, so your baby's data stays private.")
                    .font(NurtureTypography.body)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .padding(.top, 40)
        .padding(.bottom, 20)
    }

    // MARK: - Quick Prompts
    private var quickPromptsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Questions")
                .font(NurtureTypography.headline)
                .foregroundColor(NurtureColors.text(for: colorScheme))
                .padding(.horizontal, 4)

            FlowLayout(spacing: 8) {
                ForEach(QuickPrompt.allCases) { prompt in
                    QuickPromptChip(prompt: prompt) {
                        sendMessage(prompt.rawValue)
                    }
                }
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Questions Remaining Banner
    private var questionsRemainingBanner: some View {
        HStack {
            Image(systemName: "sparkles")
                .foregroundColor(NurtureColors.milestoneGold)

            Text("\(subscriptionManager.aiQuestionsRemaining) AI questions remaining today")
                .font(NurtureTypography.caption)
                .foregroundColor(NurtureColors.text(for: colorScheme))

            Spacer()

            Button("Upgrade") {
                subscriptionManager.showPaywall = true
            }
            .font(NurtureTypography.caption)
            .fontWeight(.semibold)
            .foregroundColor(NurtureColors.sageFallback)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(NurtureColors.milestoneGold.opacity(0.1))
    }

    // MARK: - Input Area
    private var chatInputArea: some View {
        HStack(spacing: 12) {
            // Text Field
            HStack {
                TextField("Ask about your baby...", text: $inputText, axis: .vertical)
                    .font(NurtureTypography.body)
                    .lineLimit(1...5)
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        if !inputText.isEmpty {
                            sendMessage(inputText)
                        }
                    }

                if !inputText.isEmpty {
                    Button {
                        inputText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background {
                RoundedRectangle(cornerRadius: 24)
                    .fill(.ultraThinMaterial)
            }

            // Send Button
            Button {
                sendMessage(inputText)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(
                        inputText.isEmpty || viewModel.isGenerating
                            ? NurtureColors.secondaryText(for: colorScheme)
                            : NurtureColors.sageFallback
                    )
            }
            .disabled(inputText.isEmpty || viewModel.isGenerating)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - Actions
    private func sendMessage(_ text: String) {
        guard !text.isEmpty else { return }

        // Check subscription
        if subscriptionManager.checkAndShowPaywallIfNeeded() {
            return
        }

        // Use AI question
        subscriptionManager.useAIQuestion()

        // Send message
        let messageText = text
        inputText = ""
        showQuickPrompts = false

        Task {
            await viewModel.sendMessage(messageText)
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        withAnimation(.spring(response: 0.3)) {
            if viewModel.isGenerating {
                proxy.scrollTo("typing", anchor: .bottom)
            } else if let lastMessage = filteredMessages.last {
                proxy.scrollTo(lastMessage.id, anchor: .bottom)
            }
        }
    }

    private func clearChat() {
        guard let baby = appState.currentBaby else { return }
        for message in messages where message.baby?.id == baby.id {
            modelContext.delete(message)
        }
    }
}

// MARK: - Chat Bubble
struct ChatBubble: View {
    let message: ChatMessage
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        HStack {
            if message.isUser {
                Spacer(minLength: 60)
            }

            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(NurtureTypography.body)
                    .foregroundColor(message.isUser ? .white : NurtureColors.text(for: colorScheme))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background {
                        if message.isUser {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(NurtureColors.sageFallback)
                        } else {
                            RoundedRectangle(cornerRadius: 20)
                                .fill(.ultraThinMaterial)
                        }
                    }

                Text(message.formattedTime)
                    .font(NurtureTypography.caption2)
                    .foregroundColor(NurtureColors.secondaryText(for: colorScheme))
            }

            if !message.isUser {
                Spacer(minLength: 60)
            }
        }
    }
}

// MARK: - Typing Indicator
struct TypingIndicator: View {
    @State private var animating = false

    var body: some View {
        HStack {
            HStack(spacing: 4) {
                ForEach(0..<3) { index in
                    Circle()
                        .fill(NurtureColors.sageFallback)
                        .frame(width: 8, height: 8)
                        .scaleEffect(animating ? 1 : 0.5)
                        .animation(
                            .easeInOut(duration: 0.6)
                            .repeatForever()
                            .delay(Double(index) * 0.2),
                            value: animating
                        )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(.ultraThinMaterial)
            }

            Spacer()
        }
        .onAppear { animating = true }
    }
}

// MARK: - Quick Prompt Chip
struct QuickPromptChip: View {
    let prompt: QuickPrompt
    let action: () -> Void

    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: prompt.icon)
                    .font(.system(size: 12))

                Text(prompt.rawValue)
                    .font(NurtureTypography.caption)
            }
            .foregroundColor(NurtureColors.text(for: colorScheme))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
            }
        }
    }
}

// MARK: - Flow Layout
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = FlowResult(in: proposal.width ?? 0, spacing: spacing, subviews: subviews)
        return CGSize(width: proposal.width ?? 0, height: result.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = FlowResult(in: bounds.width, spacing: spacing, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            let position = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
            subviews[index].place(at: position, proposal: ProposedViewSize(frame.size))
        }
    }

    struct FlowResult {
        var frames: [CGRect] = []
        var height: CGFloat = 0

        init(in width: CGFloat, spacing: CGFloat, subviews: Subviews) {
            var x: CGFloat = 0
            var y: CGFloat = 0
            var rowHeight: CGFloat = 0

            for subview in subviews {
                let size = subview.sizeThatFits(.unspecified)
                if x + size.width > width && x > 0 {
                    x = 0
                    y += rowHeight + spacing
                    rowHeight = 0
                }
                frames.append(CGRect(x: x, y: y, width: size.width, height: size.height))
                rowHeight = max(rowHeight, size.height)
                x += size.width + spacing
            }
            height = y + rowHeight
        }
    }
}

#Preview {
    ChatView()
        .environmentObject(AppState())
        .environmentObject(SubscriptionManager())
        .modelContainer(for: [ChatMessage.self, Baby.self], inMemory: true)
}
