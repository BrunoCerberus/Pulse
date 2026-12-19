import Foundation

final class MockRemoteConfigService: RemoteConfigService, @unchecked Sendable {
    var supabaseURLValue: String?
    var shouldThrowOnFetch = false

    func fetchAndActivate() async throws {
        if shouldThrowOnFetch {
            throw RemoteConfigError.fetchFailed
        }
    }

    func getStringOrNil(forKey key: RemoteConfigKey) -> String? {
        switch key {
        case .supabaseURL: supabaseURLValue
        }
    }

    var supabaseURL: String? {
        supabaseURLValue
    }
}
