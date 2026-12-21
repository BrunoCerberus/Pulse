import Combine
import Foundation

final class MockSettingsService: SettingsService {
    var preferences: UserPreferences = .default
    var fetchPreferencesResult: Result<UserPreferences, Error>?
    var fetchPreferencesDelay: TimeInterval = 0

    func fetchPreferences() -> AnyPublisher<UserPreferences, Error> {
        let publisher = (fetchPreferencesResult ?? .success(preferences)).publisher
        if fetchPreferencesDelay > 0 {
            return publisher
                .delay(for: .seconds(fetchPreferencesDelay), scheduler: DispatchQueue.main)
                .eraseToAnyPublisher()
        }
        return publisher.eraseToAnyPublisher()
    }

    func savePreferences(_ preferences: UserPreferences) -> AnyPublisher<Void, Error> {
        self.preferences = preferences
        return Just(())
            .setFailureType(to: Error.self)
            .eraseToAnyPublisher()
    }
}
