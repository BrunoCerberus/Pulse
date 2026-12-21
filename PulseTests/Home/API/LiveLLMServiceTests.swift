import Combine
import EntropyCore
import Foundation
@testable import Pulse
import Testing

/// Test double for `LLMModelManager` that lets a test drive `modelIsLoaded`
/// without a real GGUF model.
final class MockLLMModelManager: LLMModelManaging, @unchecked Sendable {
    var modelIsLoaded: Bool = false
    var modelIsAvailable: Bool = true
    var loadModelCallCount = 0
    var unloadModelCallCount = 0
    var cancelGenerationCallCount = 0

    func loadModel(progressHandler: @escaping @Sendable (Double) -> Void) async throws {
        loadModelCallCount += 1
        progressHandler(1.0)
        modelIsLoaded = true
    }

    func unloadModel() async {
        unloadModelCallCount += 1
        modelIsLoaded = false
    }

    func cancelGeneration() {
        cancelGenerationCallCount += 1
    }

    // swiftlint:disable:next function_parameter_count
    func generate(
        prompt _: String,
        systemPrompt _: String,
        maxTokens _: Int,
        stopSequences _: [String],
        temperature _: Float,
        topP _: Float,
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish()
        }
    }
}

@Suite("LiveLLMService Tests")
struct LiveLLMServiceTests {
    @Test("LiveLLMService can be instantiated")
    func canBeInstantiated() {
        let service = LiveLLMService()
        // Compile-time protocol conformance check
        let _: any LLMService = service
    }

    @Test("modelStatusPublisher returns correct publisher type")
    func modelStatusPublisherReturnsCorrectType() {
        let service = LiveLLMService()
        let publisher = service.modelStatusPublisher
        // Type annotation verifies publisher type at compile time
        let _: AnyPublisher<LLMModelStatus, Never> = publisher
    }

    @Test("isModelLoaded returns false initially")
    func isModelLoadedReturnsFalseInitially() {
        let service = LiveLLMService()
        #expect(service.isModelLoaded == false)
    }

    @Test("generateStream returns correct type")
    func generateStreamReturnsCorrectType() {
        let service = LiveLLMService()
        let stream = service.generateStream(prompt: "test", systemPrompt: nil, config: .default)
        // Type annotation verifies stream type at compile time
        let _: AsyncThrowingStream<String, Error> = stream
    }

    @Test("cancelGeneration can be called safely")
    func cancelGenerationCanBeCalledSafely() {
        let service = LiveLLMService()
        service.cancelGeneration()
        #expect(service.isModelLoaded == false)
    }

    @Test("isModelLoaded reads the manager, not a cached status")
    func isModelLoadedReadsManager() async throws {
        let manager = MockLLMModelManager()
        let service = LiveLLMService(modelManager: manager)
        #expect(service.isModelLoaded == false)

        try await service.loadModel()
        #expect(service.isModelLoaded == true)

        // A memory-pressure unload can release the model without going through
        // this service, leaving a stale `.ready` status. The manager must win.
        manager.modelIsLoaded = false
        #expect(service.isModelLoaded == false)
    }

    @Test("Digest reloads the model after a memory-pressure unload")
    func digestReloadsAfterMemoryPressureUnload() async throws {
        let manager = MockLLMModelManager()
        let llm = LiveLLMService(modelManager: manager)
        let feed = LiveFeedService(llmService: llm)

        try await llm.loadModel()
        #expect(feed.isModelReady == true)

        // Memory pressure unloads the model behind the service's back, leaving
        // the status subject reporting `.ready`. The guard must consult the
        // manager instead of skipping the reload.
        manager.modelIsLoaded = false
        #expect(feed.isModelReady == false)

        try await feed.loadModelIfNeeded()
        #expect(manager.loadModelCallCount == 2)
        #expect(feed.isModelReady == true)
    }
}
