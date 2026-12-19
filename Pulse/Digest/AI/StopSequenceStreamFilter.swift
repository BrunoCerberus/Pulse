import Foundation

/// Streaming stop-sequence filter used by `LLMModelManager`'s inference loop.
///
/// Stop markers can split across chunk boundaries (e.g. `"</summ"` + `"ary>"`),
/// so the filter keeps a rolling `pending` buffer and only emits text that is
/// definitely not the start of a possible marker. At most `maxStopLen - 1`
/// trailing characters are retained, bounding memory by the longest stop
/// sequence plus the current chunk.
struct StopSequenceStreamFilter {
    private let stopSequences: [String]
    private let retainCount: Int
    private var pending = ""
    private var stopDetected = false

    init(stopSequences: [String]) {
        self.stopSequences = stopSequences
        retainCount = max((stopSequences.map(\.count).max() ?? 0) - 1, 0)
    }

    /// Whether a stop marker has been found and emitted.
    var didStop: Bool {
        stopDetected
    }

    /// Appends a chunk and returns the text safe to emit now (may be empty).
    /// On a stop marker, returns the prefix before the earliest marker and
    /// discards the rest.
    mutating func append(_ chunk: String) -> String {
        pending += chunk

        if let stopRange = Self.earliestStopRange(in: pending, stopSequences: stopSequences) {
            let prefix = String(pending[..<stopRange.lowerBound])
            pending = ""
            stopDetected = true
            return prefix
        }

        guard pending.count > retainCount else { return "" }
        let splitIndex = pending.index(pending.endIndex, offsetBy: -retainCount)
        let emittable = String(pending[..<splitIndex])
        pending = String(pending[splitIndex...])
        return emittable
    }

    /// Returns text held back for a possible split marker when generation ends
    /// without a stop marker.
    mutating func flushTail() -> String {
        guard !stopDetected else { return "" }
        defer { pending = "" }
        return pending
    }

    /// Returns the range of the earliest-starting stop sequence found in `text`,
    /// or `nil` if none is present. Ties broken by earliest start index so
    /// truncation always happens at the first marker boundary.
    private static func earliestStopRange(in text: String, stopSequences: [String]) -> Range<String.Index>? {
        var earliest: Range<String.Index>?
        for stop in stopSequences where !stop.isEmpty {
            if let range = text.range(of: stop) {
                if earliest == nil || range.lowerBound < earliest!.lowerBound {
                    earliest = range
                }
            }
        }
        return earliest
    }
}
