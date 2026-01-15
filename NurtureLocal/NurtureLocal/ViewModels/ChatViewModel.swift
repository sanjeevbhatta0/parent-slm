//
//  ChatViewModel.swift
//  NurtureLocal
//
//  ViewModel for AI chat functionality
//

import Foundation
import SwiftData
import Combine

@MainActor
final class ChatViewModel: ObservableObject {
    // MARK: - Published State
    @Published private(set) var isGenerating = false
    @Published private(set) var currentResponse = ""
    @Published private(set) var error: Error?

    // MARK: - Dependencies
    private var modelContext: ModelContext?
    private var baby: Baby?
    private let aiService = AIService()

    // MARK: - Configuration
    func configure(modelContext: ModelContext, baby: Baby?) {
        self.modelContext = modelContext
        self.baby = baby
        aiService.configure(with: modelContext)

        // Load model if not already loaded
        Task {
            await loadModelIfNeeded()
        }
    }

    private func loadModelIfNeeded() async {
        guard !MLManager.shared.isModelLoaded else { return }

        do {
            try await aiService.loadModel()
        } catch {
            self.error = error
        }
    }

    // MARK: - Send Message
    func sendMessage(_ text: String) async {
        guard let modelContext = modelContext,
              let baby = baby else {
            error = ChatError.notConfigured
            return
        }

        // Create user message
        let userMessage = ChatMessage(
            baby: baby,
            role: .user,
            content: text
        )
        modelContext.insert(userMessage)

        // Start generation
        isGenerating = true
        currentResponse = ""

        do {
            // Generate response with RAG context
            let responseMessage = try await aiService.chat(
                message: text,
                baby: baby
            ) { [weak self] token in
                self?.currentResponse += token
            }

            // Save response
            modelContext.insert(responseMessage)
            try modelContext.save()

        } catch {
            self.error = error

            // Create error message
            let errorMessage = ChatMessage(
                baby: baby,
                role: .assistant,
                content: "I'm sorry, I encountered an issue. Please try again. Error: \(error.localizedDescription)"
            )
            modelContext.insert(errorMessage)
        }

        isGenerating = false
        currentResponse = ""
    }

    // MARK: - Cancel Generation
    func cancelGeneration() {
        aiService.cancelGeneration()
        isGenerating = false
    }

    // MARK: - Model Status
    var isModelLoaded: Bool {
        MLManager.shared.isModelLoaded
    }

    var modelLoadingProgress: Double {
        aiService.loadingProgress
    }

    var modelLoadingStatus: String {
        aiService.loadingStatus
    }
}

// MARK: - Errors
enum ChatError: LocalizedError {
    case notConfigured
    case modelNotLoaded
    case generationFailed

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Chat is not properly configured."
        case .modelNotLoaded:
            return "AI model is not loaded."
        case .generationFailed:
            return "Failed to generate response."
        }
    }
}
