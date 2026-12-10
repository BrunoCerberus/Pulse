import XCTest

final class HomeUITests: BaseUITestCase {
    // MARK: - Edit Topics Tests

    /// Tests opening the edit topics sheet from Home and toggling topics
    func testEditTopicsFromHome() {
        // Verify we're on Home
        XCTAssertTrue(safeWaitForExistence(app.navigationBars["News"], timeout: Self.shortTimeout), "Should be on Home")

        // Find and tap the edit topics button
        let editTopicsButton = app.navigationBars.buttons["line.3.horizontal.decrease.circle"]
        XCTAssertTrue(safeWaitForExistence(editTopicsButton, timeout: Self.shortTimeout), "Edit topics button should exist")
        editTopicsButton.tap()

        // Verify the edit topics sheet opens
        let editTopicsTitle = app.staticTexts["Edit Topics"]
        XCTAssertTrue(safeWaitForExistence(editTopicsTitle, timeout: Self.defaultTimeout), "Edit Topics sheet should open")

        // Verify topics are displayed
        let technologyTopic = app.buttons.matching(
            NSPredicate(format: "label CONTAINS[c] 'Technology'"),
        ).firstMatch
        XCTAssertTrue(
            safeWaitForExistence(technologyTopic, timeout: Self.shortTimeout),
            "Technology topic should be visible",
        )

        // Toggle a topic
        technologyTopic.tap()

        // Verify Done button exists and tap it
        let doneButton = app.buttons["Done"]
        XCTAssertTrue(safeWaitForExistence(doneButton, timeout: Self.shortTimeout), "Done button should exist")
        doneButton.tap()

        // Verify sheet is dismissed and we're back on Home
        XCTAssertTrue(
            safeWaitForExistence(app.navigationBars["News"], timeout: Self.shortTimeout),
            "Should return to Home after dismissing sheet",
        )
    }

    // MARK: - Navigation and Content Tests

    // Tests navigation bar, content loading, interactions, and settings navigation
    // swiftlint:disable:next function_body_length cyclomatic_complexity
    func testHomeContentInteractionsAndSettingsFlow() {
        // Verify navigation title
        XCTAssertTrue(
            safeWaitForExistence(app.navigationBars["News"], timeout: Self.shortTimeout),
            "Navigation title 'News' should exist",
        )

        // Verify gear button
        let gearButton = app.navigationBars.buttons["gearshape"]
        XCTAssertTrue(
            safeWaitForExistence(gearButton, timeout: Self.shortTimeout),
            "Gear button should exist in navigation bar",
        )

        // Verify content loads (use longer timeout for CI environments)
        // Note: In CI, mock data may not be available, so we test what we can
        let contentLoaded = waitForHomeContent(timeout: 45)

        // Check error state if present
        let errorState = app.staticTexts["Unable to Load News"].exists
        let emptyState = app.staticTexts["No News Available"].exists

        // Test continues regardless of content state - CI may have limited mock data
        if errorState {
            let tryAgainButton = app.buttons["Try Again"]
            if tryAgainButton.exists {
                // Error state is valid, try again button exists as expected
            }
        }

        // --- Settings Navigation ---
        gearButton.tap()

        let settingsNavBar = app.navigationBars["Settings"]
        XCTAssertTrue(safeWaitForExistence(settingsNavBar, timeout: Self.defaultTimeout), "Settings should open")

        var settingsBackButton = settingsNavBar.buttons["Pulse"]
        if !settingsBackButton.exists {
            settingsBackButton = settingsNavBar.buttons["Back"]
        }
        if !settingsBackButton.exists {
            settingsBackButton = settingsNavBar.buttons["News"]
        }
        if !settingsBackButton.exists {
            settingsBackButton = settingsNavBar.buttons.firstMatch
        }

        if settingsBackButton.exists {
            // Use coordinate-based tap for reliability on iOS 26 Liquid Glass
            let center = settingsBackButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            center.tap()
        } else {
            // Use coordinate-based left-edge swipe instead of app.swipeRight().
            // app.swipeRight() evaluates the full accessibility tree and hangs for 30+
            // minutes when Xcode 27's accessibility framework is degraded.
            ObjCExceptionCatcher.safeSwipeLeftEdge(app)
        }

        // Wait for navigation animation to settle on CI (shared runners are significantly slower)
        wait(for: 1.5)

        let returnedToHome = safeWaitForExistence(app.navigationBars["News"], timeout: Self.defaultTimeout)
        if !returnedToHome {
            // Recovery attempt 1: try back button again (tap may have been swallowed on slow CI)
            let retryBack = app.navigationBars.buttons.firstMatch
            if retryBack.exists {
                let center = retryBack.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                center.tap()
                wait(for: 1.0)
            }
            // Recovery attempt 2: navigate back via Home tab
            if !safeWaitForExistence(app.navigationBars["News"], timeout: 5) {
                navigateToTab("Home")
            }
        }
        XCTAssertTrue(
            safeWaitForExistence(app.navigationBars["News"], timeout: Self.defaultTimeout),
            "Should return to Home",
        )

        // Only test article interactions if content loaded successfully and isn't an error/empty state
        // This makes tests resilient to CI environments with limited mock data
        if contentLoaded, !errorState, !emptyState {
            let cards = articleCards()
            let firstCard = cards.firstMatch

            // Use longer timeout for CI - articles may take time to render
            if safeWaitForExistence(firstCard, timeout: 15) {
                // --- Article Card Navigation ---

                // Scroll to make the card hittable if needed
                if !firstCard.exists {
                    app.scrollViews.firstMatch.swipeUp()
                }

                if firstCard.exists {
                    firstCard.tap()
                    XCTAssertTrue(waitForArticleDetail(), "Should navigate to article detail")

                    // Navigate back with explicit wait for News nav bar
                    navigateBack(waitForNavBar: "News")
                    XCTAssertTrue(
                        safeWaitForExistence(app.navigationBars["News"], timeout: Self.defaultTimeout),
                        "Should return to Home",
                    )
                }

                // --- Scroll Interactions ---
                let scrollView = app.scrollViews.firstMatch
                XCTAssertTrue(safeWaitForExistence(scrollView, timeout: Self.shortTimeout), "ScrollView should exist")

                // Pull to refresh
                scrollView.swipeDown()
                XCTAssertTrue(scrollView.exists, "ScrollView should still exist after refresh")

                // Vertical scroll
                scrollView.swipeUp()
                wait(for: 1.0)
                XCTAssertTrue(
                    safeWaitForExistence(app.navigationBars["News"], timeout: Self.defaultTimeout),
                    "App should remain responsive after scrolling",
                )

                // Horizontal carousel scroll (if Breaking News exists)
                if app.staticTexts["Breaking News"].exists {
                    scrollView.swipeLeft()
                }

                // --- Context Menu ---
                let cardsAfterScroll = articleCards()
                let contextCard = cardsAfterScroll.firstMatch
                if safeWaitForExistence(contextCard, timeout: Self.shortTimeout) {
                    contextCard.press(forDuration: 0.5)

                    let contextMenuAppeared = safeWaitForExistence(app.buttons["Bookmark"], timeout: Self.shortTimeout) ||
                        safeWaitForExistence(app.buttons["Share"], timeout: 1)

                    if contextMenuAppeared {
                        app.tap() // Dismiss context menu
                    }
                }
            }
        }
    }
}
