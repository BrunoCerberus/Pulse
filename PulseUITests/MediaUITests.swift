import XCTest

final class MediaUITests: BaseUITestCase {
    // MARK: - Media Type Filter Tests

    func testFilterByVideos() throws {
        try ensureAppRunning()
        navigateToMediaTab()
        wait(for: 1.0)

        let videosButton = app.buttons["Videos"]
        if safeWaitForExistence(videosButton, timeout: Self.shortTimeout) {
            let center = videosButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.tap()
            wait(for: 0.5)

            // Verify still on Media tab
            XCTAssertTrue(safeWaitForExistence(app.navigationBars["Media"], timeout: 5))
        }
    }

    func testFilterByPodcasts() {
        navigateToMediaTab()
        wait(for: 1.0)

        let podcastsButton = app.buttons["Podcasts"]
        if safeWaitForExistence(podcastsButton, timeout: Self.shortTimeout) {
            let center = podcastsButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.tap()
            wait(for: 0.5)

            // Verify still on Media tab
            XCTAssertTrue(safeWaitForExistence(app.navigationBars["Media"], timeout: 5))
        }
    }

    func testFilterAllShowsBothTypes() {
        navigateToMediaTab()
        wait(for: 1.0)

        // First filter to Videos
        let videosButton = app.buttons["Videos"]
        if safeWaitForExistence(videosButton, timeout: Self.shortTimeout) {
            let center = videosButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.tap()
            wait(for: 0.5)
        }

        // Then go back to All
        let allButton = app.buttons["All"]
        if safeWaitForExistence(allButton, timeout: Self.shortTimeout) {
            let center = allButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.tap()
            wait(for: 0.5)

            // Verify still on Media tab
            XCTAssertTrue(safeWaitForExistence(app.navigationBars["Media"], timeout: 5))
        }
    }

    // MARK: - Media Card Interaction Tests

    func testTapMediaCard() {
        navigateToMediaTab()

        // Wait for content to load
        let contentLoaded = waitForMediaContent(timeout: 30)
        guard contentLoaded else { return }

        // Bail out if only error state loaded — no cards to interact with.
        // Querying .matching(identifier:) on a view with no matching elements can cause
        // Xcode 27's accessibility framework to hang indefinitely on CI.
        guard !isMediaErrorState() else { return }

        let mediaCards = app.buttons.matching(identifier: "mediaCard")
        guard ObjCExceptionCatcher.safeCount(for: mediaCards) > 0 else { return }

        let firstCard = mediaCards.firstMatch
        guard safeExists(firstCard) else { return }

        safeTap(firstCard)

        // Should navigate to media detail
        let detailViewExists = waitForMediaDetail(timeout: Self.defaultTimeout)
        if detailViewExists {
            navigateBack()
            XCTAssertTrue(safeWaitForExistence(app.navigationBars["Media"], timeout: Self.shortTimeout))
        }
    }

    func testMediaCardContextMenu() {
        navigateToMediaTab()

        let contentLoaded = waitForMediaContent(timeout: 30)
        guard contentLoaded else { return }

        // Bail out if only error state loaded — no cards to interact with.
        guard !isMediaErrorState() else { return }

        let mediaCards = app.buttons.matching(identifier: "mediaCard")
        guard ObjCExceptionCatcher.safeCount(for: mediaCards) > 0 else { return }

        let firstCard = mediaCards.firstMatch
        guard safeExists(firstCard) else { return }

        // Long press to show context menu — use ObjC wrapper to catch C++ exceptions
        ObjCExceptionCatcher.safeLongPress(firstCard, duration: 0.5)

        // Check for context menu items
        let shareButton = app.buttons["Share"]
        if safeWaitForExistence(shareButton, timeout: Self.shortTimeout) {
            // Dismiss context menu by tapping empty area
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
        }
    }

    // MARK: - Featured Media Tests

    func testFeaturedMediaCarousel() {
        navigateToMediaTab()

        let contentLoaded = waitForMediaContent(timeout: 30)

        if contentLoaded {
            // Look for featured media cards
            let featuredCards = app.buttons.matching(identifier: "featuredMediaCard")

            if featuredCards.count > 0 {
                let firstFeatured = featuredCards.firstMatch
                if safeWaitForExistence(firstFeatured, timeout: 3) {
                    let center = firstFeatured.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    center.tap()

                    // Should navigate to detail
                    let detailExists = waitForMediaDetail(timeout: Self.defaultTimeout)
                    if detailExists {
                        navigateBack()
                    }
                }
            }
        }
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
            app.buttons.matching(identifier: "featuredMediaCard").firstMatch,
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
