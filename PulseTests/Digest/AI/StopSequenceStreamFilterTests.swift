import Foundation
@testable import Pulse
import Testing

@Suite("StopSequenceStreamFilter Tests")
struct StopSequenceStreamFilterTests {
    @Test("Emits chunks unchanged when no stop marker is present")
    func emitsPlainTextChunks() {
        var filter = StopSequenceStreamFilter(stopSequences: ["</end>"])
        // 5 chars are retained against a possible split marker, so the first
        // chunk emits everything except its last 5 characters.
        #expect(filter.append("Hello ") == "H")
        #expect(filter.append("world") == "ello ")
        #expect(!filter.didStop)
        #expect(filter.flushTail() == "world")
    }

    @Test("Truncates at a stop marker within a single chunk")
    func truncatesOnCompleteMarker() {
        var filter = StopSequenceStreamFilter(stopSequences: ["</end>"])
        #expect(filter.append("Hello </end> world") == "Hello ")
        #expect(filter.didStop)
        #expect(filter.flushTail() == "")
    }

    @Test("Detects a marker split across chunk boundaries")
    func detectsMarkerSplitAcrossChunks() {
        var filter = StopSequenceStreamFilter(stopSequences: ["</summ>"])
        #expect(filter.append("Summary </su") == "Summar")
        #expect(!filter.didStop)
        #expect(filter.append("mm>tail") == "y ")
        #expect(filter.didStop)
        #expect(filter.flushTail() == "")
    }

    @Test("Retains only the longest partial-marker tail")
    func retainsLongestPartialMarkerTail() {
        var filter = StopSequenceStreamFilter(stopSequences: ["<|endoftext|>"])
        // "abc" is shorter than the longest retained tail (11 chars), so it
        // must be held back rather than emitted.
        #expect(filter.append("abc") == "")
        #expect(filter.flushTail() == "abc")
    }

    @Test("Flushes the tail when generation ends without a marker")
    func flushesTailWithoutMarker() {
        var filter = StopSequenceStreamFilter(stopSequences: ["</end>"])
        _ = filter.append("0123456789")
        #expect(filter.flushTail() == "56789")
    }

    @Test("Empty stop sequences emit every chunk")
    func emptyStopSequencesEmitsEverything() {
        var filter = StopSequenceStreamFilter(stopSequences: [])
        #expect(filter.append("all") == "all")
        #expect(filter.append(" of") == " of")
        #expect(!filter.didStop)
    }

    @Test("Truncates at the earliest marker when several are present")
    func truncatesAtEarliestMarker() {
        var filter = StopSequenceStreamFilter(stopSequences: ["<|b|>", "<|a|>"])
        #expect(filter.append("text <|a|> then <|b|>") == "text ")
        #expect(filter.didStop)
    }
}
