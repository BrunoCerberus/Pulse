import Foundation

/// Remote Config keys for API credentials.
enum RemoteConfigKey: String {
    case supabaseURL = "supabase_url"
}

/// Protocol for Remote Config operations.
protocol RemoteConfigService: Sendable {
    /// Fetches and activates remote config values.
    func fetchAndActivate() async throws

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
