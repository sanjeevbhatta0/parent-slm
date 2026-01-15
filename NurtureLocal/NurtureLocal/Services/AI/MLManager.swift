//
//  MLManager.swift
//  NurtureLocal
//
//  On-device AI inference manager for Llama 3.2 1B
//  Uses ExecuTorch with 4-bit quantization for optimal performance
//

import Foundation
import Combine
import os.log

/// MLManager handles all on-device LLM inference using ExecuTorch
/// Designed for privacy-first operation with no network calls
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

    // MARK: - Private Properties
    private var executorchModule: ExecutorchModule?
    private var tokenizer: LlamaTokenizer?
    private var generationTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.nurturelocal", category: "MLManager")

    // Model Configuration for Llama 3.2 1B (4-bit quantized)
    private let config = ModelConfig(
        modelName: "llama-3.2-1b-instruct",
        quantization: .int4,
        contextLength: 2048,
        maxNewTokens: 512,
        temperature: 0.7,
        topP: 0.9,
        repetitionPenalty: 1.1
    )

    // MARK: - System Prompt
    private let systemPrompt = """
    You are a calm, evidence-based Pediatric Nurse AI assistant named "Nurture". You provide \
    supportive, reassuring guidance to new parents about infant care.

    Guidelines:
    - Always be warm, empathetic, and non-judgmental
    - Provide evidence-based advice when possible
    - Acknowledge parental instincts and validate concerns
    - For medical emergencies, always recommend contacting a healthcare provider
    - Consider the baby's specific context (age, recent logs) when giving advice
    - Keep responses concise but thorough
    - Use simple language, avoid medical jargon when possible
    - Never diagnose conditions - suggest consulting professionals for concerns

    Remember: You are a supportive guide, not a replacement for medical professionals.
    """

    // MARK: - Initialization
    private init() {
        logger.info("MLManager initialized")
    }

    // MARK: - Model Loading
    func loadModel() async throws {
        guard !isModelLoaded else {
            logger.info("Model already loaded")
            return
        }

        loadingStatus = "Preparing model..."
        loadingProgress = 0.0

        do {
            // Step 1: Locate model file
            loadingStatus = "Locating model file..."
            loadingProgress = 0.1
            let modelPath = try getModelPath()
            logger.info("Model path: \(modelPath)")

            // Step 2: Initialize tokenizer
            loadingStatus = "Loading tokenizer..."
            loadingProgress = 0.3
            tokenizer = try await loadTokenizer()
            logger.info("Tokenizer loaded successfully")

            // Step 3: Load ExecuTorch module with 4-bit quantized weights
            loadingStatus = "Loading model weights..."
            loadingProgress = 0.5
            executorchModule = try await loadExecutorchModule(from: modelPath)
            logger.info("ExecuTorch module loaded")

            // Step 4: Warm up the model
            loadingStatus = "Warming up model..."
            loadingProgress = 0.8
            try await warmupModel()

            // Step 5: Complete
            loadingProgress = 1.0
            loadingStatus = "Model ready"
            isModelLoaded = true
            logger.info("Model loaded successfully and ready for inference")

        } catch {
            lastError = .modelLoadFailed(error.localizedDescription)
            loadingStatus = "Failed to load model"
            logger.error("Failed to load model: \(error.localizedDescription)")
            throw error
        }
    }

    // MARK: - Inference
    func generate(
        prompt: String,
        context: ChatContext? = nil,
        onToken: @escaping (String) -> Void
    ) async throws -> GenerationResult {
        guard isModelLoaded else {
            throw MLError.modelNotLoaded
        }

        guard !isGenerating else {
            throw MLError.alreadyGenerating
        }

        isGenerating = true
        defer { isGenerating = false }

        let startTime = Date()
        var generatedTokens: [String] = []

        do {
            // Build the full prompt with context
            let fullPrompt = buildPrompt(userMessage: prompt, context: context)
            logger.debug("Full prompt length: \(fullPrompt.count) characters")

            // Tokenize input
            guard let tokenizer = tokenizer else {
                throw MLError.tokenizerNotLoaded
            }

            let inputTokens = try tokenizer.encode(fullPrompt)
            logger.debug("Input tokens: \(inputTokens.count)")

            // Check context length
            guard inputTokens.count < config.contextLength - config.maxNewTokens else {
                throw MLError.contextTooLong
            }

            // Generate tokens
            var currentTokens = inputTokens
            var outputTokens: [Int] = []

            for _ in 0..<config.maxNewTokens {
                // Check for cancellation
                try Task.checkCancellation()

                // Forward pass through the model
                guard let module = executorchModule else {
                    throw MLError.modelNotLoaded
                }

                let logits = try await module.forward(tokens: currentTokens)

                // Sample next token with temperature and top-p
                let nextToken = sampleToken(
                    logits: logits,
                    temperature: config.temperature,
                    topP: config.topP
                )

                // Check for end of sequence
                if tokenizer.isEndOfSequence(nextToken) {
                    break
                }

                // Decode and emit token
                let tokenString = try tokenizer.decode([nextToken])
                generatedTokens.append(tokenString)
                onToken(tokenString)

                outputTokens.append(nextToken)
                currentTokens = inputTokens + outputTokens
            }

            let endTime = Date()
            let responseTimeMs = Int(endTime.timeIntervalSince(startTime) * 1000)
            let fullResponse = generatedTokens.joined()

            logger.info("Generation complete: \(outputTokens.count) tokens in \(responseTimeMs)ms")

            return GenerationResult(
                text: fullResponse,
                tokenCount: outputTokens.count,
                responseTimeMs: responseTimeMs,
                tokensPerSecond: Double(outputTokens.count) / (Double(responseTimeMs) / 1000.0)
            )

        } catch is CancellationError {
            logger.info("Generation cancelled")
            throw MLError.generationCancelled
        } catch {
            logger.error("Generation failed: \(error.localizedDescription)")
            throw MLError.generationFailed(error.localizedDescription)
        }
    }

    func cancelGeneration() {
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
    }

    // MARK: - Private Methods
    private func buildPrompt(userMessage: String, context: ChatContext?) -> String {
        var prompt = "<|begin_of_text|>"

        // System prompt
        prompt += "<|start_header_id|>system<|end_header_id|>\n\n"
        prompt += systemPrompt

        // Add context if available
        if let context = context {
            prompt += "\n\n" + context.toContextString()
        }

        prompt += "<|eot_id|>"

        // User message
        prompt += "<|start_header_id|>user<|end_header_id|>\n\n"
        prompt += userMessage
        prompt += "<|eot_id|>"

        // Assistant prompt
        prompt += "<|start_header_id|>assistant<|end_header_id|>\n\n"

        return prompt
    }

    private func getModelPath() throws -> String {
        // Look for the model file in the app bundle or documents directory
        let modelFileName = "llama-3.2-1b-instruct-q4.pte" // ExecuTorch format

        // Check bundle first
        if let bundlePath = Bundle.main.path(forResource: "llama-3.2-1b-instruct-q4", ofType: "pte") {
            return bundlePath
        }

        // Check documents directory (for downloaded models)
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let modelPath = documentsPath.appendingPathComponent("Models/\(modelFileName)")

        if FileManager.default.fileExists(atPath: modelPath.path) {
            return modelPath.path
        }

        throw MLError.modelNotFound
    }

    private func loadTokenizer() async throws -> LlamaTokenizer {
        // Load the tokenizer from bundled resources
        guard let tokenizerPath = Bundle.main.path(forResource: "tokenizer", ofType: "model") else {
            throw MLError.tokenizerNotFound
        }
        return try LlamaTokenizer(modelPath: tokenizerPath)
    }

    private func loadExecutorchModule(from path: String) async throws -> ExecutorchModule {
        // Load the ExecuTorch model with 4-bit quantization
        return try ExecutorchModule(modelPath: path, quantization: config.quantization)
    }

    private func warmupModel() async throws {
        // Run a short inference to warm up the model
        guard let tokenizer = tokenizer, let module = executorchModule else { return }

        let warmupTokens = try tokenizer.encode("Hello")
        _ = try await module.forward(tokens: warmupTokens)
    }

    private func sampleToken(logits: [Float], temperature: Double, topP: Double) -> Int {
        // Apply temperature
        var scaledLogits = logits.map { Float($0) / Float(temperature) }

        // Softmax
        let maxLogit = scaledLogits.max() ?? 0
        scaledLogits = scaledLogits.map { exp($0 - maxLogit) }
        let sumExp = scaledLogits.reduce(0, +)
        var probs = scaledLogits.map { $0 / sumExp }

        // Top-p (nucleus) sampling
        let sortedIndices = probs.indices.sorted { probs[$0] > probs[$1] }
        var cumulativeProb: Float = 0.0
        var topPIndices: [Int] = []

        for idx in sortedIndices {
            topPIndices.append(idx)
            cumulativeProb += probs[idx]
            if cumulativeProb >= Float(topP) {
                break
            }
        }

        // Renormalize probabilities
        let topPSum = topPIndices.map { probs[$0] }.reduce(0, +)
        for idx in topPIndices {
            probs[idx] /= topPSum
        }

        // Sample from the distribution
        let random = Float.random(in: 0..<1)
        var cumulative: Float = 0.0

        for idx in topPIndices {
            cumulative += probs[idx]
            if random < cumulative {
                return idx
            }
        }

        return topPIndices.last ?? 0
    }

    // MARK: - Model Info
    var modelInfo: ModelInfo {
        ModelInfo(
            name: config.modelName,
            quantization: config.quantization.rawValue,
            contextLength: config.contextLength,
            isLoaded: isModelLoaded,
            memoryUsageMB: estimatedMemoryUsage
        )
    }

    private var estimatedMemoryUsage: Int {
        // Llama 3.2 1B with 4-bit quantization: ~700MB
        isModelLoaded ? 700 : 0
    }
}

// MARK: - Supporting Types
struct ModelConfig {
    let modelName: String
    let quantization: QuantizationType
    let contextLength: Int
    let maxNewTokens: Int
    let temperature: Double
    let topP: Double
    let repetitionPenalty: Double
}

enum QuantizationType: String {
    case float16 = "FP16"
    case int8 = "INT8"
    case int4 = "INT4"
}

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

    var errorDescription: String? {
        switch self {
        case .modelNotFound:
            return "Model file not found. Please ensure the model is downloaded."
        case .modelNotLoaded:
            return "Model is not loaded. Please wait for the model to load."
        case .modelLoadFailed(let reason):
            return "Failed to load model: \(reason)"
        case .tokenizerNotFound:
            return "Tokenizer file not found."
        case .tokenizerNotLoaded:
            return "Tokenizer is not loaded."
        case .contextTooLong:
            return "Input is too long for the model's context window."
        case .generationFailed(let reason):
            return "Generation failed: \(reason)"
        case .generationCancelled:
            return "Generation was cancelled."
        case .alreadyGenerating:
            return "A generation is already in progress."
        }
    }
}

// MARK: - ExecuTorch Module Wrapper
/// Wrapper for the ExecuTorch runtime
/// This would be implemented using the actual ExecuTorch Swift bindings
class ExecutorchModule {
    private let modelPath: String
    private let quantization: QuantizationType

    // In production, this would hold the actual ExecuTorch Module reference
    // private var module: ETModule?

    init(modelPath: String, quantization: QuantizationType) throws {
        self.modelPath = modelPath
        self.quantization = quantization

        // Initialize ExecuTorch runtime
        // In production:
        // self.module = try ETModule(filePath: modelPath)
    }

    func forward(tokens: [Int]) async throws -> [Float] {
        // In production, this would:
        // 1. Convert tokens to tensor
        // 2. Run forward pass through ExecuTorch
        // 3. Return logits

        // Placeholder implementation
        return Array(repeating: 0.0, count: 128256) // Llama 3.2 vocab size
    }
}

// MARK: - Llama Tokenizer Wrapper
/// Wrapper for the Llama tokenizer
/// Uses SentencePiece or tiktoken under the hood
class LlamaTokenizer {
    private let modelPath: String

    // Special token IDs for Llama 3.2
    private let bosTokenId = 128000
    private let eosTokenId = 128001
    private let padTokenId = 128002

    init(modelPath: String) throws {
        self.modelPath = modelPath
        // In production: Load SentencePiece model
    }

    func encode(_ text: String) throws -> [Int] {
        // In production: Use actual tokenizer
        // Placeholder: Simple character-based encoding
        return text.unicodeScalars.map { Int($0.value) % 32000 }
    }

    func decode(_ tokens: [Int]) throws -> String {
        // In production: Use actual tokenizer
        // Placeholder
        return tokens.compactMap { UnicodeScalar($0 % 128) }.map { String($0) }.joined()
    }

    func isEndOfSequence(_ token: Int) -> Bool {
        return token == eosTokenId
    }
}
