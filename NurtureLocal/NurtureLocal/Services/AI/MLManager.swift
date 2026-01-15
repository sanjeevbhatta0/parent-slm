//
//  MLManager.swift
//  NurtureLocal
//
//  On-device AI inference manager using llama.cpp
//  Supports Llama 3.2 1B with 4-bit quantization for optimal iOS performance
//

import Foundation
import Combine
import os.log

/// MLManager handles all on-device LLM inference
/// Uses llama.cpp for efficient inference with GGUF quantized models
@MainActor
final class MLManager: ObservableObject {
    // MARK: - Singleton
    static let shared = MLManager()

    // MARK: - Published State
    @Published private(set) var isModelLoaded: Bool = false
    @Published private(set) var isGenerating: Bool = false
    @Published private(set) var loadingProgress: Double = 0.0
    @Published private(set) var loadingStatus: String = "Not loaded"
    @Published private(set) var lastError: MLError?
    @Published private(set) var modelInfo: ModelInfo?

    // MARK: - Private Properties
    private var llamaContext: LlamaContext?
    private let logger = Logger(subsystem: "com.nurturelocal", category: "MLManager")
    private let modelDownloadManager = ModelDownloadManager.shared

    // Model Configuration
    private let modelFileName = "llama-3.2-1b-instruct-q4_k_m.gguf"
    private let expectedModelSize: Int64 = 750_000_000 // ~750MB for Q4_K_M

    // MARK: - System Prompt
    private let systemPrompt = """
    You are a calm, evidence-based Pediatric Nurse AI assistant named "Nurture". You provide \
    supportive, reassuring guidance to new parents about infant care.

    Guidelines:
    - Always be warm, empathetic, and non-judgmental
    - Provide evidence-based advice when possible
    - Acknowledge parental instincts and validate concerns
    - For medical emergencies, always recommend contacting a healthcare provider immediately
    - Consider the baby's specific context (age, recent logs) when giving advice
    - Keep responses concise but thorough (2-3 paragraphs max)
    - Use simple language, avoid medical jargon when possible
    - Never diagnose conditions - suggest consulting professionals for concerns
    - If unsure, say so and recommend professional consultation

    Remember: You are a supportive guide, not a replacement for medical professionals.
    """

    // MARK: - Initialization
    private init() {
        logger.info("MLManager initialized")
    }

    // MARK: - Model State
    var isModelAvailable: Bool {
        modelDownloadManager.isModelDownloaded(modelFileName)
    }

    var downloadProgress: Double {
        modelDownloadManager.downloadProgress
    }

    // MARK: - Model Loading
    func loadModel() async throws {
        guard !isModelLoaded else {
            logger.info("Model already loaded")
            return
        }

        do {
            // Step 1: Check if model exists, download if needed
            if !isModelAvailable {
                loadingStatus = "Model not found. Please download first."
                throw MLError.modelNotFound
            }

            // Step 2: Get model path
            loadingStatus = "Locating model file..."
            loadingProgress = 0.1
            let modelPath = try getModelPath()
            logger.info("Model path: \(modelPath)")

            // Step 3: Initialize llama.cpp context
            loadingStatus = "Initializing inference engine..."
            loadingProgress = 0.2

            let config = LlamaConfig.default
            llamaContext = LlamaContext(config: config)

            // Step 4: Load model with progress tracking
            loadingStatus = "Loading model weights..."
            try llamaContext?.load(from: modelPath) { [weak self] progress in
                Task { @MainActor in
                    self?.loadingProgress = 0.2 + Double(progress) * 0.7
                }
            }

            // Step 5: Warmup
            loadingStatus = "Warming up model..."
            loadingProgress = 0.95
            try await warmupModel()

            // Complete
            loadingProgress = 1.0
            loadingStatus = "Model ready"
            isModelLoaded = true

            // Update model info
            if let context = llamaContext {
                modelInfo = ModelInfo(
                    name: "Llama 3.2 1B Instruct",
                    quantization: "Q4_K_M",
                    contextLength: Int(context.contextSize),
                    vocabSize: Int(context.vocabSize),
                    isLoaded: true,
                    memoryUsageMB: 750
                )
            }

            logger.info("Model loaded successfully")

        } catch {
            lastError = error as? MLError ?? .modelLoadFailed(error.localizedDescription)
            loadingStatus = "Failed to load model"
            loadingProgress = 0
            logger.error("Failed to load model: \(error.localizedDescription)")
            throw error
        }
    }

    func unloadModel() {
        llamaContext?.unload()
        llamaContext = nil
        isModelLoaded = false
        modelInfo = nil
        loadingStatus = "Not loaded"
        loadingProgress = 0
        logger.info("Model unloaded")
    }

    // MARK: - Generation
    func generate(
        prompt: String,
        context: ChatContext? = nil,
        onToken: @escaping (String) -> Void
    ) async throws -> GenerationResult {
        guard isModelLoaded, let llamaContext = llamaContext else {
            throw MLError.modelNotLoaded
        }

        guard !isGenerating else {
            throw MLError.alreadyGenerating
        }

        isGenerating = true
        defer { isGenerating = false }

        // Build full prompt with Llama 3.2 chat format
        let fullPrompt = buildPrompt(userMessage: prompt, context: context)
        logger.debug("Prompt length: \(fullPrompt.count) characters")

        // Configure generation parameters
        var params = GenerationParams.chat
        params.maxTokens = 512
        params.temperature = 0.7
        params.topP = 0.9
        params.stopSequences = ["<|eot_id|>", "<|end_of_text|>", "User:", "Human:"]

        // Generate
        let result = try await llamaContext.generate(
            prompt: fullPrompt,
            params: params,
            onToken: onToken
        )

        logger.info("Generated \(result.tokenCount) tokens in \(result.responseTimeMs)ms (\(String(format: "%.1f", result.tokensPerSecond)) tok/s)")

        return GenerationResult(
            text: result.text,
            tokenCount: result.tokenCount,
            responseTimeMs: result.responseTimeMs,
            tokensPerSecond: result.tokensPerSecond
        )
    }

    func cancelGeneration() {
        llamaContext?.cancel()
        isGenerating = false
        logger.info("Generation cancelled")
    }

    // MARK: - Private Methods
    private func buildPrompt(userMessage: String, context: ChatContext?) -> String {
        var prompt = "<|begin_of_text|>"

        // System message
        prompt += "<|start_header_id|>system<|end_header_id|>\n\n"
        prompt += systemPrompt

        // Add baby context if available (RAG)
        if let context = context {
            prompt += "\n\n--- Current Baby Context ---\n"
            prompt += context.toContextString()
        }

        prompt += "<|eot_id|>"

        // User message
        prompt += "<|start_header_id|>user<|end_header_id|>\n\n"
        prompt += userMessage
        prompt += "<|eot_id|>"

        // Assistant turn start
        prompt += "<|start_header_id|>assistant<|end_header_id|>\n\n"

        return prompt
    }

    private func getModelPath() throws -> String {
        // Check bundle first (for bundled models)
        if let bundlePath = Bundle.main.path(forResource: "llama-3.2-1b-instruct-q4_k_m", ofType: "gguf") {
            return bundlePath
        }

        // Check downloads directory
        let downloadPath = modelDownloadManager.modelPath(for: modelFileName)
        if FileManager.default.fileExists(atPath: downloadPath.path) {
            return downloadPath.path
        }

        throw MLError.modelNotFound
    }

    private func warmupModel() async throws {
        guard let llamaContext = llamaContext else { return }

        // Quick warmup with minimal tokens
        _ = try await llamaContext.generate(
            prompt: "<|begin_of_text|><|start_header_id|>user<|end_header_id|>\n\nHi<|eot_id|><|start_header_id|>assistant<|end_header_id|>\n\n",
            params: GenerationParams(maxTokens: 5, temperature: 0.1, topP: 1.0, topK: 1, repeatPenalty: 1.0, repeatLastN: 0, stopSequences: []),
            onToken: { _ in }
        )
    }
}

// MARK: - Supporting Types
struct GenerationResult {
    let text: String
    let tokenCount: Int
    let responseTimeMs: Int
    let tokensPerSecond: Double
}

struct ModelInfo {
    let name: String
    let quantization: String
    let contextLength: Int
    let vocabSize: Int
    let isLoaded: Bool
    let memoryUsageMB: Int
}

enum MLError: LocalizedError {
    case modelNotFound
    case modelNotLoaded
    case modelLoadFailed(String)
    case tokenizerNotFound
    case tokenizerNotLoaded
    case contextTooLong
    case generationFailed(String)
    case generationCancelled
    case alreadyGenerating
    case downloadFailed(String)
    case insufficientStorage

    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "Model file not found. Please download the AI model first."
        case .modelNotLoaded:
            return "Model is not loaded. Please wait for the model to load."
        case .modelLoadFailed(let reason):
            return "Failed to load model: \(reason)"
        case .tokenizerNotFound:
            return "Tokenizer file not found."
        case .tokenizerNotLoaded:
            return "Tokenizer is not loaded."
        case .contextTooLong:
            return "Your message is too long. Please try a shorter question."
        case .generationFailed(let reason):
            return "Generation failed: \(reason)"
        case .generationCancelled:
            return "Response generation was cancelled."
        case .alreadyGenerating:
            return "Already generating a response. Please wait."
        case .downloadFailed(let reason):
            return "Download failed: \(reason)"
        case .insufficientStorage:
            return "Not enough storage space. The AI model requires ~750MB."
        }
    }
}
