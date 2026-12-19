import Combine
import Foundation

final class MockSummarizationService: SummarizationService, @unchecked Sendable {
    private nonisolated(unsafe) let modelStatusSubject = CurrentValueSubject<LLMModelStatus, Never>(.notLoaded)
    var generateResult: Result<String, Error> = .success(
        "This is a mock AI-generated summary of the article providing key insights and main points.",
    )
    var loadDelay: TimeInterval = 0.1
    var generateDelay: TimeInterval = 0.1

    var modelStatusPublisher: AnyPublisher<LLMModelStatus, Never> {
        modelStatusSubject.eraseToAnyPublisher()
    }

    var isModelLoaded: Bool {
        if case .ready = modelStatusSubject.value {
            return true
        }
        return false
    }

    var isModelAvailable: Bool {
        true
    }

    func loadModelIfNeeded() async throws {
        guard !isModelLoaded else { return }
        await MainActor.run { modelStatusSubject.send(.loading(progress: 0.5)) }
        try await Task.sleep(nanoseconds: UInt64(loadDelay * 1_000_000_000))
        await MainActor.run { modelStatusSubject.send(.ready) }
    }

    func summarize(article _: Article) -> AsyncThrowingStream<String, Error> {
        let generateDelay = generateDelay
        let generateResult = generateResult
        return AsyncThrowingStream { continuation in
            let task = Task {
                let delayPerWord = UInt64(generateDelay * 1_000_000_000 / 4)

                switch generateResult {
                case let .success(text):
                    for word in text.split(separator: " ") {
                        guard !Task.isCancelled else {
                            continuation.finish()
                            return
                        }
                        try? await Task.sleep(nanoseconds: delayPerWord)
                        continuation.yield(String(word) + " ")
                    }
                    continuation.finish()
                case let .failure(error):
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    func cancelSummarization() {}
}
