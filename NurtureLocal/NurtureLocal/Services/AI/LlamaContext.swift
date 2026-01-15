//
//  LlamaContext.swift
//  NurtureLocal
//
//  Low-level llama.cpp wrapper for on-device inference
//  Handles model loading, tokenization, and text generation
//

import Foundation

/// Configuration for Llama model initialization
struct LlamaConfig {
    var contextSize: Int32 = 2048
    var batchSize: Int32 = 512
    var threads: Int32 = 4
    var gpuLayers: Int32 = 0  // 0 = CPU only, >0 = use Metal
    var useMmap: Bool = true
    var useMlock: Bool = false
    var embedding: Bool = false

    static var `default`: LlamaConfig {
        var config = LlamaConfig()
        // Optimize for iPhone
        config.threads = Int32(min(ProcessInfo.processInfo.activeProcessorCount, 4))
        config.gpuLayers = 32  // Use Metal for acceleration
        return config
    }

    static var lowMemory: LlamaConfig {
        var config = LlamaConfig()
        config.contextSize = 1024
        config.batchSize = 256
        config.threads = 2
        config.gpuLayers = 0
        return config
    }
}

/// Generation parameters for text completion
struct GenerationParams {
    var maxTokens: Int = 512
    var temperature: Float = 0.7
    var topP: Float = 0.9
    var topK: Int32 = 40
    var repeatPenalty: Float = 1.1
    var repeatLastN: Int32 = 64
    var stopSequences: [String] = ["</s>", "[/INST]", "User:", "Human:"]

    static var chat: GenerationParams {
        var params = GenerationParams()
        params.temperature = 0.7
        params.topP = 0.9
        params.maxTokens = 512
        return params
    }

    static var analysis: GenerationParams {
        var params = GenerationParams()
        params.temperature = 0.3  // More deterministic for analysis
        params.topP = 0.95
        params.maxTokens = 1024
        return params
    }
}

/// Llama.cpp context wrapper
/// This class interfaces with the llama.cpp C library
final class LlamaContext {
    // MARK: - Properties
    private var model: OpaquePointer?
    private var context: OpaquePointer?
    private var batch: llama_batch?

    private let config: LlamaConfig
    private(set) var isLoaded = false
    private(set) var vocabSize: Int32 = 0
    private(set) var contextSize: Int32 = 0

    // Token IDs
    private var bosToken: Int32 = 1
    private var eosToken: Int32 = 2

    // Thread safety
    private let queue = DispatchQueue(label: "com.nurturelocal.llama", qos: .userInitiated)
    private var isCancelled = false

    // MARK: - Initialization
    init(config: LlamaConfig = .default) {
        self.config = config
        llama_backend_init()
    }

    deinit {
        unload()
        llama_backend_free()
    }

    // MARK: - Model Loading
    func load(from path: String, progressHandler: ((Float) -> Void)? = nil) throws {
        guard FileManager.default.fileExists(atPath: path) else {
            throw LlamaError.modelNotFound(path)
        }

        try queue.sync {
            // Initialize model parameters
            var modelParams = llama_model_default_params()
            modelParams.n_gpu_layers = config.gpuLayers
            modelParams.use_mmap = config.useMmap
            modelParams.use_mlock = config.useMlock

            // Set progress callback
            if let progressHandler = progressHandler {
                // Note: In actual implementation, we'd use llama.cpp's progress callback
                progressHandler(0.1)
            }

            // Load model
            model = llama_load_model_from_file(path, modelParams)
            guard model != nil else {
                throw LlamaError.modelLoadFailed
            }

            progressHandler?(0.5)

            // Initialize context parameters
            var contextParams = llama_context_default_params()
            contextParams.n_ctx = UInt32(config.contextSize)
            contextParams.n_batch = UInt32(config.batchSize)
            contextParams.n_threads = UInt32(config.threads)
            contextParams.n_threads_batch = UInt32(config.threads)

            // Create context
            context = llama_new_context_with_model(model, contextParams)
            guard context != nil else {
                llama_free_model(model)
                model = nil
                throw LlamaError.contextCreationFailed
            }

            progressHandler?(0.8)

            // Get model info
            vocabSize = llama_n_vocab(model)
            contextSize = Int32(llama_n_ctx(context))
            bosToken = llama_token_bos(model)
            eosToken = llama_token_eos(model)

            // Initialize batch
            batch = llama_batch_init(config.batchSize, 0, 1)

            isLoaded = true
            progressHandler?(1.0)
        }
    }

    func unload() {
        queue.sync {
            if let batch = batch {
                llama_batch_free(batch)
                self.batch = nil
            }
            if let context = context {
                llama_free(context)
                self.context = nil
            }
            if let model = model {
                llama_free_model(model)
                self.model = nil
            }
            isLoaded = false
        }
    }

    // MARK: - Tokenization
    func tokenize(_ text: String, addBos: Bool = true) throws -> [Int32] {
        guard isLoaded, let model = model else {
            throw LlamaError.notLoaded
        }

        let utf8Text = text.utf8CString
        let maxTokens = Int32(utf8Text.count) + (addBos ? 1 : 0)

        var tokens = [Int32](repeating: 0, count: Int(maxTokens))
        let tokenCount = llama_tokenize(
            model,
            text,
            Int32(text.utf8.count),
            &tokens,
            maxTokens,
            addBos,
            false  // special tokens
        )

        guard tokenCount >= 0 else {
            throw LlamaError.tokenizationFailed
        }

        return Array(tokens.prefix(Int(tokenCount)))
    }

    func detokenize(_ tokens: [Int32]) -> String {
        guard isLoaded, let model = model else {
            return ""
        }

        var result = ""
        for token in tokens {
            var buffer = [CChar](repeating: 0, count: 256)
            let length = llama_token_to_piece(model, token, &buffer, 256, 0, false)
            if length > 0 {
                buffer[Int(length)] = 0
                if let str = String(cString: buffer, encoding: .utf8) {
                    result += str
                }
            }
        }
        return result
    }

    func detokenizeSingle(_ token: Int32) -> String {
        guard isLoaded, let model = model else {
            return ""
        }

        var buffer = [CChar](repeating: 0, count: 256)
        let length = llama_token_to_piece(model, token, &buffer, 256, 0, false)
        if length > 0 {
            buffer[Int(length)] = 0
            return String(cString: buffer, encoding: .utf8) ?? ""
        }
        return ""
    }

    // MARK: - Generation
    func generate(
        prompt: String,
        params: GenerationParams = .chat,
        onToken: @escaping (String) -> Void
    ) async throws -> GenerationResult {
        guard isLoaded, let context = context, var batch = batch else {
            throw LlamaError.notLoaded
        }

        isCancelled = false
        let startTime = Date()

        // Tokenize prompt
        let promptTokens = try tokenize(prompt)
        var generatedTokens: [Int32] = []
        var outputText = ""

        // Clear KV cache
        llama_kv_cache_clear(context)

        // Evaluate prompt tokens in batches
        var pos: Int32 = 0
        for i in stride(from: 0, to: promptTokens.count, by: Int(config.batchSize)) {
            if isCancelled { throw LlamaError.cancelled }

            llama_batch_clear(&batch)

            let end = min(i + Int(config.batchSize), promptTokens.count)
            for j in i..<end {
                llama_batch_add(&batch, promptTokens[j], pos, [0], false)
                pos += 1
            }

            // Mark last token for logits
            if end == promptTokens.count {
                batch.logits[Int(batch.n_tokens) - 1] = 1
            }

            let result = llama_decode(context, batch)
            if result != 0 {
                throw LlamaError.decodeFailed
            }
        }

        // Generate tokens
        for _ in 0..<params.maxTokens {
            if isCancelled { throw LlamaError.cancelled }

            // Sample next token
            let nextToken = try sampleToken(context: context, params: params, generatedTokens: generatedTokens)

            // Check for EOS
            if nextToken == eosToken {
                break
            }

            // Check for stop sequences
            let tokenStr = detokenizeSingle(nextToken)
            outputText += tokenStr
            generatedTokens.append(nextToken)

            // Emit token
            await MainActor.run {
                onToken(tokenStr)
            }

            // Check stop sequences
            var shouldStop = false
            for stopSeq in params.stopSequences {
                if outputText.hasSuffix(stopSeq) {
                    outputText = String(outputText.dropLast(stopSeq.count))
                    shouldStop = true
                    break
                }
            }
            if shouldStop { break }

            // Prepare next batch
            llama_batch_clear(&batch)
            llama_batch_add(&batch, nextToken, pos, [0], true)
            pos += 1

            let result = llama_decode(context, batch)
            if result != 0 {
                throw LlamaError.decodeFailed
            }
        }

        let endTime = Date()
        let responseTimeMs = Int(endTime.timeIntervalSince(startTime) * 1000)

        return GenerationResult(
            text: outputText.trimmingCharacters(in: .whitespacesAndNewlines),
            tokenCount: generatedTokens.count,
            promptTokenCount: promptTokens.count,
            responseTimeMs: responseTimeMs,
            tokensPerSecond: Double(generatedTokens.count) / endTime.timeIntervalSince(startTime)
        )
    }

    func cancel() {
        isCancelled = true
    }

    // MARK: - Sampling
    private func sampleToken(
        context: OpaquePointer,
        params: GenerationParams,
        generatedTokens: [Int32]
    ) throws -> Int32 {
        let logits = llama_get_logits(context)
        guard let logits = logits else {
            throw LlamaError.samplingFailed
        }

        // Create candidates
        var candidates = [llama_token_data]()
        for i in 0..<vocabSize {
            candidates.append(llama_token_data(id: i, logit: logits[Int(i)], p: 0))
        }

        var candidatesArray = llama_token_data_array(
            data: &candidates,
            size: candidates.count,
            sorted: false
        )

        // Apply repetition penalty
        if !generatedTokens.isEmpty && params.repeatPenalty != 1.0 {
            let lastN = min(Int(params.repeatLastN), generatedTokens.count)
            var penaltyTokens = Array(generatedTokens.suffix(lastN))
            llama_sample_repetition_penalties(
                context,
                &candidatesArray,
                &penaltyTokens,
                penaltyTokens.count,
                params.repeatPenalty,
                0.0,  // frequency penalty
                0.0   // presence penalty
            )
        }

        // Apply temperature
        if params.temperature > 0 {
            llama_sample_top_k(context, &candidatesArray, params.topK, 1)
            llama_sample_top_p(context, &candidatesArray, params.topP, 1)
            llama_sample_temp(context, &candidatesArray, params.temperature)
            return llama_sample_token(context, &candidatesArray)
        } else {
            // Greedy sampling
            return llama_sample_token_greedy(context, &candidatesArray)
        }
    }
}

// MARK: - Generation Result
struct GenerationResult {
    let text: String
    let tokenCount: Int
    let promptTokenCount: Int
    let responseTimeMs: Int
    let tokensPerSecond: Double
}

// MARK: - Errors
enum LlamaError: LocalizedError {
    case modelNotFound(String)
    case modelLoadFailed
    case contextCreationFailed
    case notLoaded
    case tokenizationFailed
    case decodeFailed
    case samplingFailed
    case cancelled

    var errorDescription: String? {
        switch self {
        case .modelNotFound(let path):
            return "Model file not found at: \(path)"
        case .modelLoadFailed:
            return "Failed to load the model. The file may be corrupted or incompatible."
        case .contextCreationFailed:
            return "Failed to create inference context. Device may be low on memory."
        case .notLoaded:
            return "Model is not loaded."
        case .tokenizationFailed:
            return "Failed to tokenize input text."
        case .decodeFailed:
            return "Failed during model inference."
        case .samplingFailed:
            return "Failed to sample next token."
        case .cancelled:
            return "Generation was cancelled."
        }
    }
}

// MARK: - Batch Helper Extension
extension llama_batch {
    mutating func clear() {
        llama_batch_clear(&self)
    }

    mutating func add(_ token: Int32, _ pos: Int32, _ seqIds: [Int32], _ logits: Bool) {
        var seqIdsCopy = seqIds
        llama_batch_add(&self, token, pos, &seqIdsCopy, seqIds.count, logits ? 1 : 0)
    }
}
