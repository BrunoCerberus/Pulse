import Foundation

extension Article {
    private static let mockReferenceDate = Date(timeIntervalSince1970: 1_700_000_000)

    static var mockArticles: [Article] {
        [
            Article(
                id: "1",
                title: "SwiftUI 6.0 Brings Revolutionary New Features",
                description: "Apple announces major updates to SwiftUI at WWDC 2024",
                content: "Full article content here...",
                author: "John Appleseed",
                source: ArticleSource(id: "techcrunch", name: "TechCrunch"),
                url: "https://example.com/1",
                imageURL: "https://picsum.photos/400/300",
                publishedAt: mockReferenceDate,
                category: .technology,
            ),
            Article(
                id: "2",
                title: "Global Markets Rally on Economic Data",
                description: "Stock markets see gains across major indices",
                content: "Full article content here...",
                author: "Jane Doe",
                source: ArticleSource(id: "reuters", name: "Reuters"),
                url: "https://example.com/2",
                imageURL: "https://picsum.photos/400/301",
                publishedAt: mockReferenceDate.addingTimeInterval(-3600),
                category: .business,
            ),
            Article(
                id: "3",
                title: "New Study Reveals Health Benefits of Exercise",
                description: "Research shows positive effects on mental health",
                content: "Full article content here...",
                author: "Dr. Smith",
                source: ArticleSource(id: "bbc", name: "BBC Health"),
                url: "https://example.com/3",
                imageURL: "https://picsum.photos/400/302",
                publishedAt: mockReferenceDate.addingTimeInterval(-7200),
                category: .health,
            ),
            Article(
                id: "4",
                title: "Championship Finals Set New Viewership Records",
                description: "Historic game draws millions of viewers worldwide",
                content: "Full article content here...",
                author: "Sports Desk",
                source: ArticleSource(id: "espn", name: "ESPN"),
                url: "https://example.com/4",
                imageURL: "https://picsum.photos/400/303",
                publishedAt: mockReferenceDate.addingTimeInterval(-10800),
                category: .sports,
            ),
            Article(
                id: "5",
                title: "Breakthrough in Quantum Computing Research",
                description: "Scientists achieve new milestone in quantum processing",
                content: "Full article content here...",
                author: "Dr. Quantum",
                source: ArticleSource(id: "nature", name: "Nature"),
                url: "https://example.com/5",
                imageURL: "https://picsum.photos/400/304",
                publishedAt: mockReferenceDate.addingTimeInterval(-14400),
                category: .science,
            ),
        ]
    }
}
