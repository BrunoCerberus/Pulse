import Foundation

/// Remote Config keys for backend credentials.
enum RemoteConfigKey: String {
    case supabaseURL = "supabase_url"
}

/// Protocol for Remote Config operations.
protocol RemoteConfigService: Sendable {
    /// Fetches and activates remote config values.
    func fetchAndActivate() async throws

    /// Gets a string value, returning nil if empty or not found.
    func getStringOrNil(forKey key: RemoteConfigKey) -> String?

    /// Gets the Supabase project URL from remote config.
    var supabaseURL: String? { get }
}

// MARK: - Errors

enum RemoteConfigError: Error, LocalizedError {
    case fetchFailed

    var errorDescription: String? {
        switch self {
        case .fetchFailed:
            "Failed to fetch remote configuration"
        }
    }
}
