import EntropyCore
import Foundation
@testable import Pulse
import SwiftUI
import Testing

@Suite("Coordinator Tests")
@MainActor
struct CoordinatorTests {
    let serviceLocator: ServiceLocator
    let sut: Coordinator

    init() {
        serviceLocator = TestServiceLocatorFactory.createFullyMocked()
        sut = Coordinator(serviceLocator: serviceLocator)
    }

    // MARK: - Initial State Tests (Consolidated)

    @Test("Initial state has home tab selected and all paths empty")
    func initialStateIsCorrect() {
        #expect(sut.selectedTab == .home)
        #expect(sut.path(for: .home).isEmpty)
        #expect(sut.path(for: .feed).isEmpty)
        #expect(sut.path(for: .bookmarks).isEmpty)
        #expect(sut.path(for: .search).isEmpty)
    }

    // MARK: - Push Tests

    @Test("Push adds page to current tab path")
    func pushAddsPageToCurrentTabPath() {
        sut.selectedTab = .home
        let article = Article.mockArticles[0]

        sut.push(page: .articleDetail(article))

        #expect(sut.path(for: .home).count == 1)
    }

    @Test("Push to specific tab adds page to that tab")
    func pushToSpecificTabAddsPageToThatTab() {
        sut.selectedTab = .home
        let article = Article.mockArticles[0]

        sut.push(page: .articleDetail(article), in: .feed)

        #expect(sut.path(for: .feed).count == 1)
        #expect(sut.path(for: .home).isEmpty)
    }

    @Test("Push settings to home tab")
    func pushSettingsToHomeTab() {
        sut.selectedTab = .home

        sut.push(page: .settings)

        #expect(sut.path(for: .home).count == 1)
    }

    @Test("Multiple pushes stack pages")
    func multiplePushesStackPages() {
        sut.selectedTab = .home
        let article1 = Article.mockArticles[0]
        let article2 = Article.mockArticles[1]

        sut.push(page: .articleDetail(article1))
        sut.push(page: .articleDetail(article2))

        #expect(sut.path(for: .home).count == 2)
    }

    // MARK: - Pop Tests

    @Test("Pop removes last page from current tab")
    func popRemovesLastPageFromCurrentTab() {
        sut.selectedTab = .home
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article))
        #expect(sut.path(for: .home).count == 1)

        sut.pop()

        #expect(sut.path(for: .home).isEmpty)
    }

    @Test("Pop on empty path does nothing")
    func popOnEmptyPathDoesNothing() {
        sut.selectedTab = .home
        #expect(sut.path(for: .home).isEmpty)

        sut.pop()

        #expect(sut.path(for: .home).isEmpty)
    }

    @Test("Pop removes only last page")
    func popRemovesOnlyLastPage() {
        sut.selectedTab = .home
        let article1 = Article.mockArticles[0]
        let article2 = Article.mockArticles[1]
        sut.push(page: .articleDetail(article1))
        sut.push(page: .articleDetail(article2))
        #expect(sut.path(for: .home).count == 2)

        sut.pop()

        #expect(sut.path(for: .home).count == 1)
    }

    @Test("Pop removes last page from media tab")
    func popRemovesLastPageFromMediaTab() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .media)
        sut.switchTab(to: .media)
        #expect(sut.path(for: .media).count == 1)

        sut.pop()

        #expect(sut.path(for: .media).isEmpty)
    }

    @Test("Pop removes last page from feed tab")
    func popRemovesLastPageFromFeedTab() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .feed)
        sut.switchTab(to: .feed)
        #expect(sut.path(for: .feed).count == 1)

        sut.pop()

        #expect(sut.path(for: .feed).isEmpty)
    }

    @Test("Pop removes last page from bookmarks tab")
    func popRemovesLastPageFromBookmarksTab() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .bookmarks)
        sut.switchTab(to: .bookmarks)
        #expect(sut.path(for: .bookmarks).count == 1)

        sut.pop()

        #expect(sut.path(for: .bookmarks).isEmpty)
    }

    @Test("Pop removes last page from search tab")
    func popRemovesLastPageFromSearchTab() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .search)
        sut.switchTab(to: .search)
        #expect(sut.path(for: .search).count == 1)

        sut.pop()

        #expect(sut.path(for: .search).isEmpty)
    }

    // MARK: - Pop To Root Tests

    @Test("Pop to root clears current tab path")
    func popToRootClearsCurrentTabPath() {
        sut.selectedTab = .home
        let article1 = Article.mockArticles[0]
        let article2 = Article.mockArticles[1]
        sut.push(page: .articleDetail(article1))
        sut.push(page: .articleDetail(article2))

        sut.popToRoot()

        #expect(sut.path(for: .home).isEmpty)
    }

    @Test("Pop to root in specific tab clears that tab")
    func popToRootInSpecificTabClearsThatTab() {
        sut.selectedTab = .home
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .feed)

        sut.popToRoot(in: .feed)

        #expect(sut.path(for: .feed).isEmpty)
    }

    @Test("Pop to root does not affect other tabs")
    func popToRootDoesNotAffectOtherTabs() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .home)
        sut.push(page: .articleDetail(article), in: .feed)

        sut.popToRoot(in: .home)

        #expect(sut.path(for: .home).isEmpty)
        #expect(sut.path(for: .feed).count == 1)
    }

    // MARK: - Switch Tab Tests

    @Test("Switch tab changes selected tab")
    func switchTabChangesSelectedTab() {
        sut.selectedTab = .home

        sut.switchTab(to: .search)

        #expect(sut.selectedTab == .search)
    }

    @Test("Switch tab with popToRoot clears target tab")
    func switchTabWithPopToRootClearsTargetTab() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .feed)

        sut.switchTab(to: .feed, popToRoot: true)

        #expect(sut.selectedTab == .feed)
        #expect(sut.path(for: .feed).isEmpty)
    }

    @Test("Switch tab without popToRoot preserves navigation")
    func switchTabWithoutPopToRootPreservesNavigation() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .feed)

        sut.switchTab(to: .feed, popToRoot: false)

        #expect(sut.selectedTab == .feed)
        #expect(sut.path(for: .feed).count == 1)
    }

    // MARK: - Tab Independence Tests

    @Test("Each tab maintains independent navigation")
    func eachTabMaintainsIndependentNavigation() {
        let article = Article.mockArticles[0]

        sut.push(page: .articleDetail(article), in: .home)
        sut.push(page: .settings, in: .home)
        sut.push(page: .articleDetail(article), in: .feed)
        sut.push(page: .articleDetail(article), in: .bookmarks)

        #expect(sut.path(for: .home).count == 2)
        #expect(sut.path(for: .feed).count == 1)
        #expect(sut.path(for: .bookmarks).count == 1)
        #expect(sut.path(for: .search).isEmpty)
    }

    @Test("Switching tabs preserves all navigation state")
    func switchingTabsPreservesAllNavigationState() {
        let article = Article.mockArticles[0]
        sut.push(page: .articleDetail(article), in: .home)
        sut.push(page: .articleDetail(article), in: .feed)

        sut.switchTab(to: .search)
        sut.switchTab(to: .bookmarks)
        sut.switchTab(to: .home)

        #expect(sut.path(for: .home).count == 1)
        #expect(sut.path(for: .feed).count == 1)
    }

    // MARK: - ViewModel Lazy Initialization Tests (Consolidated)

    @Test("All ViewModels are lazily initialized and non-nil after access")
    func allViewModelsAreLazilyInitialized() {
        // Access each viewModel to trigger lazy initialization.
        // Properties are non-optional; verify they are all distinct instances.
        let identifiers: Set<ObjectIdentifier> = [
            ObjectIdentifier(sut.viewModels.homeViewModel),
            ObjectIdentifier(sut.viewModels.mediaViewModel),
            ObjectIdentifier(sut.viewModels.feedViewModel),
            ObjectIdentifier(sut.viewModels.bookmarksViewModel),
            ObjectIdentifier(sut.viewModels.searchViewModel),
            ObjectIdentifier(sut.viewModels.settingsViewModel),
        ]
        #expect(identifiers.count == 6)
    }

    // MARK: - AppTab Tests

    @Test("AppTab has all expected cases with symbol images")
    func appTabHasAllExpectedCasesWithSymbols() {
        let allTabs = AppTab.allCases
        #expect(allTabs.count == 5)
        #expect(allTabs.contains(.home))
        #expect(allTabs.contains(.media))
        #expect(allTabs.contains(.feed))
        #expect(allTabs.contains(.bookmarks))
        #expect(allTabs.contains(.search))

        for tab in AppTab.allCases {
            #expect(!tab.symbolImage.isEmpty)
        }
    }
}
