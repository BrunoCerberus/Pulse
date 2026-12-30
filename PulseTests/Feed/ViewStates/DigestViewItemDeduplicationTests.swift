import Foundation
@testable import Pulse
import Testing

@Suite("DigestViewItem Deduplication Tests")
struct DigestViewItemDeduplicationTests {
    @Test("Overlap of exactly 0.5 keeps both items (threshold is strict >)")
    func overlapExactlyHalfKept() {
        // Two 4-word paragraphs sharing 2 words: 2/4 = 0.5, not > 0.5, so
        // the second item is kept.
        let content = "alpha beta gamma delta\n\nalpha beta epsilon zeta"
        #expect(DigestViewItem.deduplicateContent(content) == content)
    }

    @Test("Overlap above 0.5 drops the later item")
    func overlapAboveHalfDropped() {
        // Second paragraph shares 3 of 4 words with the first: 3/4 = 0.75.
        let content = """
        alpha beta gamma delta

        alpha beta gamma epsilon

        zeta sigma omega kappa
        """
        #expect(
            DigestViewItem.deduplicateContent(content)
                == "alpha beta gamma delta\n\nzeta sigma omega kappa",
        )
    }

    @Test("Deduplication preserves the original order of kept items")
    func orderPreserved() {
        // Paragraph 3 duplicates paragraph 1; paragraph 2 sits between them.
        // Kept items must stay in their original positions (1, 2), not be
        // reordered by the removal.
        let content = """
        alpha beta gamma delta

        zeta sigma omega kappa

        alpha beta gamma delta
        """
        #expect(
            DigestViewItem.deduplicateContent(content)
                == "alpha beta gamma delta\n\nzeta sigma omega kappa",
        )
    }

    @Test("Sentences of 10 chars or fewer are kept without comparison")
    func shortSentencesNeverDropped() {
        // Both "Tech up" fragments are <= 10 chars normalized, so the
        // duplicate is kept even though it is identical to the first.
        let content = "Tech up. Tech up. The technology industry grew quickly this year"
        #expect(DigestViewItem.deduplicateContent(content) == content)
    }

    @Test("Short sentences are still indexed, so later matches are dropped")
    func shortSentenceIndexed() {
        // "Tech up" is too short to be compared itself, but its word "tech"
        // is indexed, so the third sentence (shared word: tech) is dropped
        // against it. The joined result gains the trailing period.
        let content = "Tech up. Some other sentence here. The tech industry grew rapidly"
        #expect(
            DigestViewItem.deduplicateContent(content)
                == "Tech up. Some other sentence here.",
        )
    }
}
