import Combine
import Foundation

/// Mock `SharedURLImportService` used in unit and UI tests.
///
/// Tests can preload `pendingURLs` to simulate a queued state, then call
/// `processPendingItems()` to flush them through `pendingURLPublisher`.
final class MockSharedURLImportService: SharedURLImportService, @unchecked Sendable {
    private let pendingURLSubject = PassthroughSubject<URL, Never>()

    /// URLs that will be emitted on the next `processPendingItems()` call.
    var pendingURLs: [URL] = []

    /// Number of times `processPendingItems()` has been invoked.
    private(set) var processCallCount = 0

    var pendingURLPublisher: AnyPublisher<URL, Never> {
        pendingURLSubject.eraseToAnyPublisher()
    }

    var hasPendingItems: Bool {
        !pendingURLs.isEmpty
    }

    func processPendingItems() {
        processCallCount += 1
        let snapshot = pendingURLs
        pendingURLs.removeAll()
        for url in snapshot {
            pendingURLSubject.send(url)
        }
    }
}
