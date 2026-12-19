import Combine
import Foundation

final class MockLLMService: LLMService, @unchecked Sendable {
    var modelStatus: LLMModelStatus = .notLoaded
    var generateResult: Result<String, Error> = .success(
        "Mock AI digest content with enough words to trigger progress updates during generation.",
    )
    var loadDelay: TimeInterval = 0.1
    var generateDelay: TimeInterval = 0.1
    var shouldSimulateMemoryPressure = false
    var modelAvailable = true

    // Call tracking for tests
    var loadModelCallCount = 0
    var cancelGenerationCallCount = 0

    private nonisolated(unsafe) let modelStatusSubject = CurrentValueSubject<LLMModelStatus, Never>(.notLoaded)

    var modelStatusPublisher: AnyPublisher<LLMModelStatus, Never> {
        modelStatusSubject.eraseToAnyPublisher()
    }

    var isModelLoaded: Bool {
        get {
            if case .ready = modelStatusSubject.value {
                return true
            }
            return false
        }
        set {
            if newValue {
                modelStatusSubject.send(.ready)
            } else {
                modelStatusSubject.send(.notLoaded)
            }
        }
    }

    var isModelAvailable: Bool {
        modelAvailable
    }

    func loadModel() async throws {
        loadModelCallCount += 1
        await MainActor.run { modelStatusSubject.send(.loading(progress: 0.5)) }
        try await Task.sleep(nanoseconds: UInt64(loadDelay * 1_000_000_000))

        if shouldSimulateMemoryPressure {
            await MainActor.run { modelStatusSubject.send(.error("Memory pressure")) }
            throw LLMError.memoryPressure
        }

        await MainActor.run { modelStatusSubject.send(.ready) }
    }

    func unloadModel() async {
        await MainActor.run { modelStatusSubject.send(.notLoaded) }
    }

    func generateStream(
        prompt _: String,
        systemPrompt _: String?,
        config _: LLMInferenceConfig,
    ) -> AsyncThrowingStream<String, Error> {
        let generateDelay = generateDelay
        let generateResult = generateResult
        return AsyncThrowingStream { continuation in
            Task {
                // Use generateDelay per word for longer running stream
                let delayPerWord = UInt64(generateDelay * 1_000_000_000 / 4)

                switch generateResult {
                case let .success(text):
                    for word in text.split(separator: " ") {
                        try? await Task.sleep(nanoseconds: delayPerWord)
                        continuation.yield(String(word) + " ")
                    }
                    continuation.finish()
                case let .failure(error):
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    func cancelGeneration() {
        cancelGenerationCallCount += 1
    }
}
