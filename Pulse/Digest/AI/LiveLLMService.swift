import Combine
import EntropyCore
import Foundation
import os

/// Live implementation of LLMService using SwiftLlama (llama.cpp) for on-device LLM inference.
///
/// This service manages the lifecycle of on-device LLM inference, including:
/// - Model loading with progress tracking
/// - Streaming text generation via `AsyncThrowingStream`
/// - Generation cancellation
/// - Model unloading for memory management
///
/// ## Thread Safety
/// All operations are designed to be called from the main actor context.
/// Background inference is handled internally with proper continuation management.
final class LiveLLMService: LLMService, @unchecked Sendable {
    private let modelManager: any LLMModelManaging
    private let modelStatusSubject = CurrentValueSubject<LLMModelStatus, Never>(.notLoaded)

    /// Streaming generation task (`generateStream`). Guarded by `lock` (H4) -
    /// it's written from the stream-build closure (arbitrary executor) and read
    /// from `cancelGeneration()` (any thread).
    private var generationTask: Task<Void, Never>?

    /// Async-safe lock protecting `generationTask`.
    private let lock = OSAllocatedUnfairLock()

    var modelStatusPublisher: AnyPublisher<LLMModelStatus, Never> {
        modelStatusSubject.eraseToAnyPublisher()
    }

    var isModelLoaded: Bool {
        // Read the manager as the source of truth. A memory-warning unload can
        // release the model without going through this service, which would
        // otherwise leave a stale `.ready` status and make `loadModelIfNeeded`
        // skip the reload.
        modelManager.modelIsLoaded
    }

    var isModelAvailable: Bool {
        modelManager.modelIsAvailable
    }

    init(modelManager: any LLMModelManaging = LLMModelManager.shared) {
        self.modelManager = modelManager
    }

    func loadModel() async throws {
        sendStatus(.loading(progress: 0.0))

        do {
            try await modelManager.loadModel { [weak self] progress in
                self?.sendStatus(.loading(progress: progress))
            }
            sendStatus(.ready)
        } catch {
            sendStatus(.error(error.localizedDescription))
            throw error
        }
    }

    func unloadModel() async {
        await modelManager.unloadModel()
        sendStatus(.notLoaded)
    }

    private func sendStatus(_ status: LLMModelStatus) {
        // M12: always dispatch async to main so status events stay FIFO.
        // The previous synchronous main-thread fast-path could deliver an
        // on-main terminal `.ready`/`.error` BEFORE an off-main `.loading(_)`
        // that was queued earlier, reordering the status stream.
        DispatchQueue.main.async { [weak self] in
            self?.modelStatusSubject.send(status)
        }
    }

    // NOTE: The buffered `AnyPublisher` form of generation was removed - every
    // in-app consumer streams via `generateStream`.

    func generateStream(
        prompt: String,
        systemPrompt: String?,
        config: LLMInferenceConfig,
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { [weak self] continuation in
            guard let self else {
                continuation.finish(throwing: LLMError.serviceUnavailable)
                return
            }

            // H4: assign the streaming task under the lock.
            lock.withLock {
                self.generationTask = Task {
                    do {
                        // Check if model is loaded
                        guard self.modelManager.modelIsLoaded else {
                            throw LLMError.modelNotLoaded
                        }

                        // Get the token stream from the manager. L9: forward the
                        // per-call sampling parameters so e.g. topic extraction
                        // runs at its intended low temperature instead of the
                        // global default.
                        let tokens = self.modelManager.generate(
                            prompt: prompt,
                            systemPrompt: systemPrompt ?? LLMModelManager.defaultSystemPrompt,
                            maxTokens: config.maxTokens,
                            stopSequences: config.stopSequences,
                            temperature: config.temperature,
                            topP: config.topP,
                        )

                        for try await token in tokens {
                            if Task.isCancelled {
                                break
                            }
                            continuation.yield(token)
                        }
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                }
            }
        }
    }

    func cancelGeneration() {
        // H4: read-and-clear the task handle under the lock, then cancel
        // outside it.
        let task = lock.withLock { () -> Task<Void, Never>? in
            let task = generationTask
            generationTask = nil
            return task
        }
        task?.cancel()
        modelManager.cancelGeneration()
    }
}
