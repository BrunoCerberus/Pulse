import XCTest

final class MediaUITests: BaseUITestCase {
    // MARK: - Media Card Interaction Tests

    func testTapMediaCard() {
        navigateToMediaTab()

        // Wait for content to load; a Media regression must fail here rather than continue
        // into queries on an empty view, which can hang Xcode 27's accessibility framework.
        guard waitForMediaContent(timeout: 30), !isMediaErrorState() else {
            XCTFail("Media cards should load")
            return
        }

        // Querying .matching(identifier:) on a view with no matching elements can cause
        // Xcode 27's accessibility framework to hang indefinitely on CI.
        let mediaCards = app.buttons.matching(identifier: "mediaCard")
        guard ObjCExceptionCatcher.safeCount(for: mediaCards) > 0 else {
            XCTFail("Media tab should expose at least one media card")
            return
        }

        let firstCard = mediaCards.firstMatch
        guard safeExists(firstCard) else {
            XCTFail("First media card should exist")
            return
        }

        safeTap(firstCard)

        // Should navigate to media detail
        XCTAssertTrue(waitForMediaDetail(timeout: Self.defaultTimeout), "Tapping a media card should open media detail")
        navigateBack()
        XCTAssertTrue(safeWaitForExistence(app.navigationBars["Media"], timeout: Self.shortTimeout))
    }

    func testMediaCardContextMenu() {
        navigateToMediaTab()

        guard waitForMediaContent(timeout: 30), !isMediaErrorState() else {
            XCTFail("Media cards should load")
            return
        }

        let mediaCards = app.buttons.matching(identifier: "mediaCard")
        guard ObjCExceptionCatcher.safeCount(for: mediaCards) > 0 else {
            XCTFail("Media tab should expose at least one media card")
            return
        }

        let firstCard = mediaCards.firstMatch
        guard safeExists(firstCard) else {
            XCTFail("First media card should exist")
            return
        }

        // Long press to show context menu — use ObjC wrapper to catch C++ exceptions
        ObjCExceptionCatcher.safeLongPress(firstCard, duration: 0.5)

        // Check for context menu items
        let shareButton = app.buttons["Share"]
        XCTAssertTrue(
            safeWaitForExistence(shareButton, timeout: Self.shortTimeout),
            "Long press should present a Share action",
        )

        // Dismiss context menu by tapping empty area
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
    }

    // MARK: - Helper Methods

    /// Returns true if the Media tab is showing an error state (no cards to interact with).
    private func isMediaErrorState() -> Bool {
        safeExists(app.staticTexts["Unable to Load Media"]) ||
            safeExists(app.staticTexts["No Media Available"])
    }

    @discardableResult
    private func waitForMediaContent(timeout: TimeInterval = 30) -> Bool {
        let contentIndicators = [
            app.buttons.matching(identifier: "mediaCard").firstMatch,
            app.staticTexts["Unable to Load Media"],
            app.staticTexts["No Media Available"],
        ]
        return waitForAny(contentIndicators, timeout: timeout)
    }

    @discardableResult
    private func waitForMediaDetail(timeout: TimeInterval = 10) -> Bool {
        // Media detail has back button and share button
        let detailIndicators = [
            app.buttons["backButton"],
            app.buttons["shareButton"],
            app.buttons["square.and.arrow.up"],
        ]
        return waitForAny(detailIndicators, timeout: timeout)
    }
}
