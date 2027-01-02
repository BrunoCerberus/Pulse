import Foundation
@testable import Pulse
import Testing

/// Regression tests for the shared YouTube video-ID extractor that every
/// YouTube URL sink funnels through (inline embed, article thumbnail,
/// thumbnail view). Pins the 11-character allowlist and the YouTube host
/// check so the ID can't drift between sinks or interpolate an unvalidated
/// value into a URL from a lookalike origin.
@Suite("YouTubeVideoID extraction")
struct YouTubeVideoIDTests {
    @Test(
        "Extracts a valid ID from watch / youtu.be / embed URLs",
        arguments: [
            ("https://www.youtube.com/watch?v=dQw4w9WgXcQ", "dQw4w9WgXcQ"),
            ("https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=30s", "dQw4w9WgXcQ"),
            ("https://m.youtube.com/watch?v=dQw4w9WgXcQ", "dQw4w9WgXcQ"),
            ("https://music.youtube.com/watch?v=dQw4w9WgXcQ", "dQw4w9WgXcQ"),
            ("https://youtu.be/dQw4w9WgXcQ", "dQw4w9WgXcQ"),
            ("https://youtu.be/dQw4w9WgXcQ?t=30s", "dQw4w9WgXcQ"),
            ("https://www.youtube.com/embed/dQw4w9WgXcQ", "dQw4w9WgXcQ"),
        ],
    )
    func extractsValidIDs(urlString: String, expected: String) {
        #expect(YouTubeVideoID.extract(from: urlString) == expected)
    }

    @Test(
        "Rejects non-YouTube, malformed, and unparseable URLs",
        arguments: [
            "",
            "not-a-url",
            "https://youtube.com",
            "https://vimeo.com/123456789",
            "https://www.youtube.com/watch",
            "https://www.youtube.com/watch?v=short",
            "https://www.youtube.com/watch?v=dQw4w9WgXc",
            "https://www.youtube.com/watch?v=dQw4w9WgXcQx",
            "https://youtu.be/",
            // Host checks: lookalike origins must not yield an ID even when the
            // YouTube shape appears in the path, query, or an earlier substring.
            "https://example.com/dQw4w9WgXcQ?x=youtu.be/",
            "https://example.com/youtube.com/watch?v=dQw4w9WgXcQ",
            "https://youtube.com.evil.com/watch?v=dQw4w9WgXcQ",
            "https://notyoutube.com/watch?v=dQw4w9WgXcQ",
            "https://youtube.com@example.com/watch?v=dQw4w9WgXcQ",
        ],
    )
    func rejectsInvalid(urlString: String) {
        #expect(YouTubeVideoID.extract(from: urlString) == nil)
    }

    @Test("thumbnailURL builds the img.youtube.com URL for a valid ID")
    func thumbnailURLForValidID() {
        #expect(
            YouTubeVideoID.thumbnailURL(from: "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
                == "https://img.youtube.com/vi/dQw4w9WgXcQ/maxresdefault.jpg",
        )
    }

    @Test("thumbnailURL returns nil for an invalid or non-YouTube URL")
    func thumbnailURLForInvalidID() {
        #expect(YouTubeVideoID.thumbnailURL(from: "https://www.youtube.com/watch?v=short") == nil)
        #expect(YouTubeVideoID.thumbnailURL(from: "https://example.com/video.mp4") == nil)
    }
}
