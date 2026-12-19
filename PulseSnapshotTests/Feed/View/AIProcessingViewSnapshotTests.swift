import EntropyCore
@testable import Pulse
import SnapshotTesting
import SwiftUI
import XCTest

@MainActor
final class AIProcessingViewSnapshotTests: XCTestCase {
    func testAIProcessingViewGenerating() {
        let view = AIProcessingView(phase: .generating)
        let controller = UIHostingController(rootView: view)

        assertSnapshot(
            of: controller,
            as: SnapshotConfig.snapshotting(on: SnapshotConfig.iPhoneAir),
            record: false,
        )
    }

    func testAIProcessingViewLightMode() {
        let view = AIProcessingView(phase: .generating)
        let controller = UIHostingController(rootView: view)

        assertSnapshot(
            of: controller,
            as: SnapshotConfig.snapshotting(on: SnapshotConfig.iPhoneAirLight),
            record: false,
        )
    }
}
