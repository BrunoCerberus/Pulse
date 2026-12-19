import Combine
import Foundation

/// Mock implementation of `NetworkMonitorService` for testing and previews.
final class MockNetworkMonitorService: NetworkMonitorService {
    private let subject: CurrentValueSubject<Bool, Never>

    var isConnected: Bool {
        subject.value
    }

    var isConnectedPublisher: AnyPublisher<Bool, Never> {
        subject
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    init(isConnected: Bool = true) {
        subject = CurrentValueSubject(isConnected)
    }

    func simulateOffline() {
        subject.send(false)
    }

    func simulateOnline() {
        subject.send(true)
    }
}
