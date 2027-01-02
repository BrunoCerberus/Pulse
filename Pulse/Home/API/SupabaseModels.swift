import EntropyCore
import Foundation

// MARK: - Shared Edge Functions Payload

/// The flat article shape returned by Supabase Edge Functions.
///
/// The news feed and the search endpoint both return source, category, and
/// media fields directly on the article object (not nested), so the fields
/// and the `Article` conversion live here once instead of being copied per
/// endpoint model.
///
/// Example response:
/// ```json
/// {
///   "id": "uuid",
///   "title": "Article title",
///   "url": "https://...",
///   "image_url": "https://...",
///   "published_at": "2026-01-22T05:01:00+00:00",
///   "source_name": "The Verge",
///   "source_slug": "the-verge",
///   "category_name": "Technology",
///   "category_slug": "technology"
/// }
/// ```
protocol SupabaseArticlePayload: Codable {
    var id: String { get }
    var title: String { get }
    var summary: String? { get }
    var content: String? { get }
    var url: String { get }
    var imageUrl: String? { get }
    /// ISO8601 string from Supabase
    var publishedAt: String { get }

    // Flattened source fields (from Edge Functions)
    var sourceName: String? { get }
    var sourceSlug: String? { get }

    // Flattened category fields (from Edge Functions)
    var categoryName: String? { get }
    var categorySlug: String? { get }

    // Media fields (for podcasts and videos)
    var mediaType: String? { get } // "podcast", "video", or nil
    var mediaUrl: String? { get } // Direct URL to audio/video file
    var mediaDuration: Int? { get } // Duration in seconds
    var mediaMimeType: String? { get } // "audio/mpeg", "video/mp4", etc.
}

extension SupabaseArticlePayload {
    func toArticle() -> Article {
        Article(
            id: id,
            title: title,
            description: descriptionAndContent.description,
            content: descriptionAndContent.content,
            author: nil, // Edge Functions don't include author in list view
            source: ArticleSource(id: sourceSlug, name: sourceName ?? "Unknown"),
            url: url,
            imageURL: imageUrl,
            thumbnailURL: imageUrl, // Use same image for thumbnail
            publishedAt: parsedPublishedAt,
            category: categorySlug.flatMap { NewsCategory(rawValue: $0) },
            mediaType: derivedMediaType,
            mediaURL: mediaUrl ?? url,
            mediaDuration: mediaDuration,
            mediaMimeType: mediaMimeType,
        )
    }

    private var parsedPublishedAt: Date {
        if let parsed = SupabaseDateParsing.withFractionalSeconds.date(from: publishedAt) {
            return parsed
        }
        if let parsed = SupabaseDateParsing.withoutFractionalSeconds.date(from: publishedAt) {
            return parsed
        }

        let msg = "\(Self.self): Failed to parse date '\(publishedAt)' for \(id)"
        Logger.shared.service(msg, level: .warning)
        return .now
    }

    private var descriptionAndContent: (description: String?, content: String?) {
        // Content/description mapping for RSS feeds:
        // - If content exists: description = summary (short preview), content = content (full)
        // - If only summary exists: content = summary, description = nil (avoid duplication)
        if let fullContent = content, !fullContent.isEmpty {
            return (summary, fullContent)
        }
        if let summaryText = summary, !summaryText.isEmpty {
            return (nil, summaryText)
        }
        return (nil, nil)
    }

    private var derivedMediaType: MediaType? {
        if let type = mediaType {
            switch type {
            case "podcast": return .podcast
            case "video": return .video
            default: return nil
            }
        }

        // Fallback: derive from category_slug
        switch categorySlug {
        case "podcasts": return .podcast
        case "videos": return .video
        default: return nil
        }
    }
}

/// Shared ISO8601 parsers for Supabase date strings; both variants appear in
/// the wild depending on how the row was written.
private enum SupabaseDateParsing {
    nonisolated(unsafe) static let withFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    nonisolated(unsafe) static let withoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}

// MARK: - News/Feed Response Model

/// Article data from the news feed Edge Functions endpoint.
/// See `SupabaseArticlePayload` for the shared field shape and conversion.
struct SupabaseArticle: SupabaseArticlePayload {
    let id: String
    let title: String
    let summary: String?
    let content: String?
    let url: String
    let imageUrl: String?
    let publishedAt: String

    // Flattened source fields (from Edge Functions)
    let sourceName: String?
    let sourceSlug: String?

    // Flattened category fields (from Edge Functions)
    let categoryName: String?
    let categorySlug: String?

    // Media fields (for podcasts and videos)
    let mediaType: String? // "podcast", "video", or nil
    let mediaUrl: String? // Direct URL to audio/video file
    let mediaDuration: Int? // Duration in seconds
    let mediaMimeType: String? // "audio/mpeg", "video/mp4", etc.

    // No CodingKeys needed - convertFromSnakeCase handles all conversions
}

// MARK: - Search Response Model

/// Search result from the dedicated /api-search endpoint.
/// Returns full article data including content for search relevance.
struct SupabaseSearchResult: SupabaseArticlePayload {
    let id: String
    let title: String
    let summary: String?
    let content: String?
    let url: String
    let imageUrl: String?
    let publishedAt: String

    // Flattened fields (may be present in search results)
    let sourceName: String?
    let sourceSlug: String?
    let categoryName: String?
    let categorySlug: String?

    // Media fields (for podcasts and videos)
    let mediaType: String?
    let mediaUrl: String?
    let mediaDuration: Int?
    let mediaMimeType: String?
}
