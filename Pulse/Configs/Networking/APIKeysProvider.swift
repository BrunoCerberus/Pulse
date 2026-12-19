import Foundation

/**
 * API key storage identifiers.
 *
 * The app is Supabase-only (AGENTS.md rule 9); the legacy NewsAPI/GNews
 * resolution chain (Remote Config -> env var -> Keychain) was removed with
 * the NewsAPI transport. Only the Keychain service identifier remains, used
 * by sign-out cleanup to wipe stale entries left by older builds.
 */
enum APIKeysProvider {
    /// Keychain service identifier for API keys.
    /// Exposed at module scope so `UserDataWiper.clearAllUserData()` can wipe
    /// every entry under this service on sign-out / account deletion.
    static let keychainService: String = "com.bruno.Pulse.APIKeys"
}
