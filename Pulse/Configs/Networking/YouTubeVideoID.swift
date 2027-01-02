import Foundation

/// Single source of truth for extracting a YouTube video ID from an untrusted
/// media URL string.
///
/// `Article.mediaURL` is third-party RSS data (untrusted input per
/// `THREAT_MODEL.md`) interpolated into privileged sinks: `VideoPlayerView`'s
/// WKWebView embed HTML and the `img.youtube.com` thumbnail URLs built by
/// `Article` and `YouTubeThumbnailView`. Every call site funnels through this
/// one extractor so the 11-character ID allowlist can never drift apart between
/// sinks again (the article-thumbnail path previously interpolated an
/// unvalidated ID).
///
/// The ID is bounded to `[A-Za-z0-9_-]{11}`, so no sink can be steered to an
/// attacker-chosen path or origin through a crafted `mediaURL`.
enum YouTubeVideoID {
    /// Valid YouTube video ID shape: 11 characters of alphanumeric, hyphens, and underscores.
    /// `nonisolated(unsafe)` follows the static-formatter pattern in `SupabaseModels`:
    /// `Regex` is not formally `Sendable`, but this is an immutable shared constant.
    private nonisolated(unsafe) static let pattern = /^[A-Za-z0-9_-]{11}$/

    /// Extracts and validates the video ID from a YouTube URL.
    ///
    /// Recognises `youtube.com/watch?v=ID`, `youtu.be/ID`, and
    /// `youtube.com/embed/ID`. Returns `nil` for non-YouTube strings,
    /// unparseable URLs, or IDs that fail the 11-character allowlist.
    static func extract(from urlString: String) -> String? {
        let rawID: String?

        if urlString.contains("youtube.com/watch") {
            guard let components = URLComponents(string: urlString) else { return nil }
            rawID = components.queryItems?.first(where: { $0.name == "v" })?.value
        } else if urlString.contains("youtu.be/") {
            guard let components = URLComponents(string: urlString) else { return nil }
            rawID = components.path.split(separator: "/").first.map(String.init)
        } else if urlString.contains("youtube.com/embed/") {
            guard let components = URLComponents(string: urlString) else { return nil }
            let pathParts = components.path.split(separator: "/")
            rawID = pathParts.count >= 2 ? String(pathParts[1]) : nil
        } else {
            return nil
        }

        // Bound the ID to the allowlist before any caller interpolates it into
        // embed HTML or a thumbnail URL.
        guard let id = rawID, id.wholeMatch(of: Self.pattern) != nil else { return nil }
        return id
    }

    /// Builds the `img.youtube.com` max-resolution thumbnail URL for a YouTube
    /// URL, or `nil` when the string carries no valid video ID.
    static func thumbnailURL(from urlString: String) -> String? {
        guard let id = extract(from: urlString) else { return nil }
        return "https://img.youtube.com/vi/\(id)/maxresdefault.jpg"
    }
}
