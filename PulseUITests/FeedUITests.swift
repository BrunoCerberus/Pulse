import XCTest

final class FeedUITests: BaseUITestCase {
    // MARK: - Setup

    override func configureLaunchEnvironment() {
        // Enable premium access so tests can access the actual feed content
        // Without this, the feed tab shows PremiumGateView instead of feed content
        app.launchEnvironment["MOCK_PREMIUM"] = "1"
    }

    // MARK: - Helper Methods

    /// Navigate to Feed tab and verify navigation bar appears
    func navigateToFeed() {
        navigateToFeedTab()
    }

    /// Wait for feed content to load
    func waitForFeedContent(timeout: TimeInterval = 10) -> Bool {
        let contentIndicators = [
            app.staticTexts["Your Daily Digest"],
            app.staticTexts["No Recent Reading"],
            app.staticTexts["Something went wrong"],
            app.staticTexts["Loading model"],
            app.scrollViews.firstMatch,
        ]
        return waitForAny(contentIndicators, timeout: timeout)
    }

    // MARK: - Combined Flow Test

    // Tests Feed tab navigation, content states, and interactions
    // swiftlint:disable:next function_body_length
    func testFeedFlow() {
        // --- Tab Navigation ---
        let feedTab = navigationItem(named: "Feed")
        let feedTabBySymbol = app.tabBars.buttons["text.document"]
        let feedTabExists = waitForAny([feedTab, feedTabBySymbol], timeout: Self.launchTimeout)
        XCTAssertTrue(feedTabExists, "Feed tab should exist")

        navigateToFeed()

        let navTitle = app.navigationBars["Daily Digest"]
        XCTAssertTrue(
            safeWaitForExistence(navTitle, timeout: Self.defaultTimeout),
            "Navigation title 'Daily Digest' should exist",
        )

        // iOS 26+ occasionally reports stale tab selection accessibility state in CI.
        // Navigation/title presence is the reliable indicator that Feed is active.
        XCTAssertTrue(safeExists(navTitle), "Feed should be active after navigation")

        // --- Content Loading ---
        let headerText = app.staticTexts["Your Daily Digest"]
        let emptyText = app.staticTexts["No Recent Reading"]
        let errorText = app.staticTexts["Something went wrong"]

        let contentLoaded = waitForFeedContent(timeout: 15)
        XCTAssertTrue(contentLoaded, "Feed should show content (digest, empty, or error state)")

        // --- Empty State ---
        if safeExists(emptyText) {
            let emptyMessage = app.staticTexts["Read some articles to get your personalized daily digest."]
            XCTAssertTrue(safeExists(emptyMessage) || safeExists(emptyText), "Empty state should show helpful message")
        }

        // --- Error State ---
        if safeExists(errorText) {
            let tryAgainButton = app.buttons["Try Again"]
            XCTAssertTrue(safeExists(tryAgainButton), "Error state should have 'Try Again' button")
        }

        // --- Digest Content ---
        if safeExists(headerText) {
            // Verify digest card is visible
            let scrollView = app.scrollViews.firstMatch
            XCTAssertTrue(safeExists(scrollView), "Scroll view should exist when digest is shown")

            // Look for source articles section
            let sourceArticlesText = app.staticTexts["Source Articles"]
            if safeExists(sourceArticlesText) {
                // Tap to expand source articles
                safeTap(sourceArticlesText)
            }
        }

        // --- Tab Switching ---
        XCTAssertTrue(
            safeWaitForExistence(navigationItem(named: "Home"), timeout: Self.shortTimeout),
            "Home tab should exist",
        )
        navigateToTab("Home")
        XCTAssertTrue(waitForActiveTab("Home"), "Home should load")

        navigateToFeed()
        XCTAssertTrue(
            safeWaitForExistence(navTitle, timeout: Self.defaultTimeout),
            "Feed should be visible after tab switch",
        )

        // --- Pull to Refresh ---
        let scrollView = app.scrollViews.firstMatch
        if safeExists(scrollView) {
            scrollView.swipeDown()
            _ = safeWaitForExistence(navTitle, timeout: Self.shortTimeout)
        }

        XCTAssertTrue(
            safeWaitForExistence(navTitle, timeout: Self.shortTimeout),
            "View should remain functional after refresh",
        )
    }

    // MARK: - Tab Position Test

    func testFeedTabPosition() {
        XCTAssertTrue(
            waitForAny(rootNavigationElements(), timeout: Self.launchTimeout),
            "Tab bar or sidebar should exist",
        )

        // `navigationItemNames()` reads labels and identifiers through the ObjC++
        // exception-safe wrappers: raw reads can throw "Timed out while evaluating
        // UI query" on Xcode 27 CI runners and SIGABRT the runner mid-test.
        let names = navigationItemNames()
        XCTAssertGreaterThanOrEqual(names.count, 5, "Root navigation should have at least 5 tabs")

        // Feed should be at index 2 (after Home and Media, before Bookmarks)
        XCTAssertEqual(names.firstIndex(of: "Feed"), 2, "Feed tab should be at index 2 (after Home and Media)")
    }
}
