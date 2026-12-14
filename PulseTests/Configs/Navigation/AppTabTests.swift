import Combine
import EntropyCore
@testable import Pulse
import SwiftUI
import Testing

@Suite("AppTab Tests")
@MainActor
struct AppTabTests {
    @Test("all cases have symbolImage")
    func allCasesHaveSymbolImage() {
        let tabs: [AppTab] = [.home, .media, .feed, .bookmarks, .search]
        for tab in tabs {
            let image = tab.symbolImage
            #expect(!image.isEmpty)
        }
    }

    @Test("home tab has newspaper symbol")
    func homeTabHasNewspaperSymbol() {
        #expect(AppTab.home.symbolImage == "newspaper")
    }

    @Test("media tab has play.tv symbol")
    func mediaTabHasPlayTVSymbol() {
        #expect(AppTab.media.symbolImage == "play.tv")
    }

    @Test("feed tab has text.document symbol")
    func feedTabHasTextDocumentSymbol() {
        #expect(AppTab.feed.symbolImage == "text.document")
    }

    @Test("bookmarks tab has bookmark symbol")
    func bookmarksTabHasBookmarkSymbol() {
        #expect(AppTab.bookmarks.symbolImage == "bookmark")
    }

    @Test("search tab has magnifyingglass symbol")
    func searchTabHasMagnifyingGlassSymbol() {
        #expect(AppTab.search.symbolImage == "magnifyingglass")
    }

    @Test("all cases have symbolEffect")
    func allCasesHaveSymbolEffect() {
        let tabs: [AppTab] = [.home, .media, .feed, .bookmarks, .search]
        for tab in tabs {
            _ = tab.symbolEffect
        }
        #expect(tabs.count == AppTab.allCases.count)
    }

    @Test("all cases produce a non-empty localized title")
    func allCasesHaveLocalizedTitle() {
        for tab in AppTab.allCases {
            #expect(!tab.title.isEmpty)
        }
    }

    @Test("titles are distinct per tab")
    func titlesAreDistinct() {
        let titles = AppTab.allCases.map(\.title)
        #expect(Set(titles).count == AppTab.allCases.count)
    }

    @Test("each tab has a distinct symbolImage")
    func symbolImagesAreDistinct() {
        let images = AppTab.allCases.map(\.symbolImage)
        #expect(Set(images).count == AppTab.allCases.count)
    }

    @Test("titles match AppLocalization for the current language")
    func titlesMatchCurrentLanguage() {
        for tab in AppTab.allCases {
            #expect(tab.title == AppLocalization.shared.localized("tab.\(tab.rawValue)"))
        }
    }

    @Test("titles switch with the app's content language")
    func titlesSwitchWithContentLanguage() {
        let original = AppLocalization.shared.language
        defer { AppLocalization.shared.updateLanguage(original) }

        AppLocalization.shared.updateLanguage("pt")
        #expect(AppTab.home.title == "Início")
        #expect(AppTab.media.title == "Mídia")
        #expect(AppTab.bookmarks.title == "Salvos")
        #expect(AppTab.search.title == "Buscar")

        AppLocalization.shared.updateLanguage("es")
        #expect(AppTab.home.title == "Inicio")
        #expect(AppTab.media.title == "Medios")
        #expect(AppTab.bookmarks.title == "Guardados")
        #expect(AppTab.search.title == "Buscar")

        AppLocalization.shared.updateLanguage("en")
        #expect(AppTab.home.title == "Home")
        #expect(AppTab.media.title == "Media")
        #expect(AppTab.bookmarks.title == "Bookmarks")
        #expect(AppTab.search.title == "Search")
    }
}
