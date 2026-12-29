import Foundation

/// Pure scoring logic for the For You feed — no I/O, no dependencies, no
/// actor isolation. Lives in `Models/` because it's a value-typed algorithm,
/// not a service.
///
/// ## Algorithm: weighted Jaccard with category fallback
///
/// 1. Build the set of "article tags" — either the LLM-extracted tags
///    (Phase 3 output) if present, or the article's `category.rawValue`
///    as a single-element fallback (so cold-start users still get
///    *some* signal).
///
/// 2. Build the per-topic weights from the profile, applying time-decay
///    via `InterestTopic.currentWeight(at:halfLifeDays:)`.
///
/// 3. Score = Σ(profile.weight where topicID ∈ articleTags) /
///            max(1, Σ profile.weight)  — clamped to `[0, 1]`.
///
/// We deliberately avoid embedding similarity for v1: SwiftLlama doesn't
/// expose embeddings, and weighted-Jaccard on 3–5 article tags vs a
/// 30–50-row profile converges cleanly and is **explainable** ("matched:
/// AI, climate-change") which the "Why this?" affordance leans on.
enum ArticleScorer {
    /// Per-topic scoring inputs computed once and reused across articles:
    /// time-decay and topic-ID lowercasing depend only on the profile, not
    /// on the article being scored.
    private struct PreparedTopic {
        let topicID: String
        let lowercasedID: String
        let weight: Double
    }

    /// Cold-start fallback: without LLM extraction, match by canonical
    /// category so seeded onboarding rows score above 0.
    private static func fallbackTags(for article: Article) -> Set<String> {
        guard let categoryRaw = article.category?.rawValue else { return [] }
        return [categoryRaw.lowercased()]
    }

    private static func prepare(
        profile: [InterestTopic],
        now: Date,
        halfLifeDays: Double,
    ) -> (topics: [PreparedTopic], totalWeight: Double) {
        let topics = profile.map { topic in
            PreparedTopic(
                topicID: topic.topicID,
                lowercasedID: topic.topicID.lowercased(),
                weight: max(0, topic.currentWeight(at: now, halfLifeDays: halfLifeDays)),
            )
        }
        return (topics, topics.reduce(0) { $0 + $1.weight })
    }

    private static func score(
        article: Article,
        tags: Set<String>,
        preparedTopics: [PreparedTopic],
        totalWeight: Double,
    ) -> ScoredArticle {
        guard !tags.isEmpty else {
            return ScoredArticle(article: article, score: 0, matchedTopics: [])
        }

        var matchedWeight = 0.0
        var matchedTopics: [String] = []

        for topic in preparedTopics where tags.contains(topic.lowercasedID) {
            matchedWeight += topic.weight
            matchedTopics.append(topic.topicID)
        }

        // Clamp into [0, 1]. `totalWeight == 0` means the profile decayed
        // entirely — score 0, which keeps the For You section hidden until
        // signals refresh.
        let normalised = totalWeight > 0 ? min(1, max(0, matchedWeight / totalWeight)) : 0
        return ScoredArticle(article: article, score: normalised, matchedTopics: matchedTopics)
    }

    /// Scores `article` against `profile` using the article's extracted
    /// tags (or its category as a fallback).
    ///
    /// - Parameters:
    ///   - article: The candidate article.
    ///   - articleTags: Optional pre-extracted tags. If `nil` or empty,
    ///     falls back to `[article.category?.rawValue].compactMap { $0 }`.
    ///   - profile: The user's interest topics.
    ///   - now: Reference date for decay (override in tests).
    ///   - halfLifeDays: Half-life for time-decay of profile weights.
    /// - Returns: A `ScoredArticle` with score clamped to `[0, 1]`.
    static func score(
        article: Article,
        articleTags: [String]? = nil,
        profile: [InterestTopic],
        now: Date = .now,
        halfLifeDays: Double = 30.0,
    ) -> ScoredArticle {
        let tags: Set<String> = {
            if let articleTags, !articleTags.isEmpty {
                return Set(articleTags.map { $0.lowercased() })
            }
            return Self.fallbackTags(for: article)
        }()

        guard !profile.isEmpty else {
            return ScoredArticle(article: article, score: 0, matchedTopics: [])
        }

        let prepared = prepare(profile: profile, now: now, halfLifeDays: halfLifeDays)
        return score(
            article: article,
            tags: tags,
            preparedTopics: prepared.topics,
            totalWeight: prepared.totalWeight,
        )
    }

    /// Scores every article in `articles` against `profile`, hoisting the
    /// per-topic work (time-decay, lowercasing, total weight) out of the
    /// per-article loop. Equivalent to mapping
    /// `score(article:articleTags:profile:now:halfLifeDays:)` with nil tags
    /// over `articles`, but O(profile) once instead of once per article.
    ///
    /// - Parameters:
    ///   - articles: The candidate articles.
    ///   - profile: The user's interest topics.
    ///   - now: Reference date for decay (override in tests).
    ///   - halfLifeDays: Half-life for time-decay of profile weights.
    /// - Returns: One `ScoredArticle` per input article, in input order.
    static func scoreAll(
        articles: [Article],
        profile: [InterestTopic],
        now: Date = .now,
        halfLifeDays: Double = 30.0,
    ) -> [ScoredArticle] {
        guard !articles.isEmpty, !profile.isEmpty else {
            return articles.map { ScoredArticle(article: $0, score: 0, matchedTopics: []) }
        }

        let prepared = prepare(profile: profile, now: now, halfLifeDays: halfLifeDays)
        return articles.map { article in
            let tags = Self.fallbackTags(for: article)
            return score(
                article: article,
                tags: tags,
                preparedTopics: prepared.topics,
                totalWeight: prepared.totalWeight,
            )
        }
    }
}
