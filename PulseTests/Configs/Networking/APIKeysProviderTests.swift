import EntropyCore
import Foundation
@testable import Pulse
import Testing

@Suite("RemoteConfigKey Tests")
struct RemoteConfigKeyTests {
    @Test("RemoteConfigKey raw values are correct")
    func rawValuesAreCorrect() {
        #expect(RemoteConfigKey.supabaseURL.rawValue == "supabase_url")
    }

    @Test("RemoteConfigKey has all expected keys")
    func hasAllExpectedKeys() {
        let allKeys: [RemoteConfigKey] = [
            .supabaseURL,
        ]

        #expect(allKeys.count == 1)

        let uniqueValues = Set(allKeys.map(\.rawValue))
        #expect(uniqueValues.count == allKeys.count)
    }
}

@Suite("RemoteConfigError Tests")
struct RemoteConfigErrorTests {
    @Test("RemoteConfigError fetchFailed has description")
    func fetchFailedHasDescription() throws {
        let error = RemoteConfigError.fetchFailed

        let description = try #require(error.errorDescription)
        #expect(!description.isEmpty)
    }

    @Test("RemoteConfigError conforms to LocalizedError")
    func conformsToLocalizedError() {
        let error: LocalizedError = RemoteConfigError.fetchFailed

        #expect(error.errorDescription != nil)
    }
}

@Suite("MockRemoteConfigService Tests")
struct MockRemoteConfigServiceTests {
    @Test("MockRemoteConfigService provides configured values")
    func providesConfiguredValues() {
        let mock = MockRemoteConfigService()
        mock.supabaseURLValue = "https://test.supabase.co"

        #expect(mock.supabaseURL == "https://test.supabase.co")
    }

    @Test("MockRemoteConfigService getStringOrNil returns correct values")
    func getStringOrNilReturnsCorrectValues() {
        let mock = MockRemoteConfigService()
        mock.supabaseURLValue = "https://test.supabase.co"

        #expect(mock.getStringOrNil(forKey: .supabaseURL) == "https://test.supabase.co")
    }

    @Test("MockRemoteConfigService fetchAndActivate succeeds by default")
    func fetchAndActivateSucceedsByDefault() async throws {
        let mock = MockRemoteConfigService()

        try await mock.fetchAndActivate()
    }

    @Test("MockRemoteConfigService can simulate fetch failure")
    func canSimulateFetchFailure() async {
        let mock = MockRemoteConfigService()
        mock.shouldThrowOnFetch = true

        do {
            try await mock.fetchAndActivate()
            Issue.record("Expected fetchAndActivate to throw")
        } catch {
            #expect(error is RemoteConfigError)
        }
    }

    @Test("MockRemoteConfigService returns nil for unconfigured keys")
    func returnsNilForUnconfiguredKeys() {
        let mock = MockRemoteConfigService()

        #expect(mock.supabaseURL == nil)
    }
}
