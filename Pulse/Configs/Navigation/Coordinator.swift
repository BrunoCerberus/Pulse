import EntropyCore
import SwiftUI

/// Protocol for tabs that support animated symbol effects.
protocol AnimatedTabSelectable: CaseIterable, Hashable {
    var symbolImage: String { get }
    var symbolEffect: any DiscreteSymbolEffect & SymbolEffect { get }
}

/// Tab selection enum for the main TabView.
enum AppTab: String, CaseIterable, AnimatedTabSelectable {
    case home
    case media
    case feed
    case bookmarks
    case search

    var symbolImage: String {
        switch self {
        case .home: "newspaper"
        case .media: "play.tv"
        case .feed: "text.document"
        case .bookmarks: "bookmark"
        case .search: "magnifyingglass"
        }
    }

    var title: String {
        switch self {
        case .home: AppLocalization.localized("tab.home")
        case .media: AppLocalization.localized("tab.media")
        case .feed: AppLocalization.localized("tab.feed")
        case .bookmarks: AppLocalization.localized("tab.bookmarks")
        case .search: AppLocalization.localized("tab.search")
        }
    }

    var symbolEffect: any DiscreteSymbolEffect & SymbolEffect {
        switch self {
        case .home: .bounce
        case .media: .bounce
        case .feed: .bounce
        case .bookmarks: .bounce
        case .search: .bounce
        }
    }
}

/**
 * App-lifetime view-model registry owned by the `Coordinator`.
 *
 * Centralizes lazy VM construction so tab roots, the global mini player, and
 * the personalization/smart-briefing carousels all share one instance of each
 * interactor-backed VM (their subscriptions survive view re-instantiation).
 */
@MainActor
final class CoordinatorViewModels {
    let serviceLocator: ServiceLocator

    init(serviceLocator: ServiceLocator) {
        self.serviceLocator = serviceLocator
    }

    /// Shared HomeViewModel instance
    lazy var homeViewModel: HomeViewModel = .init(serviceLocator: serviceLocator)

    /// Shared ForYouViewModel instance for the personalization carousel
    /// embedded in `HomeView`. Lives at the Coordinator level so the
    /// underlying `ForYouDomainInteractor` keeps its profile-change
    /// subscription across `HomeView` re-instantiations.
    lazy var forYouViewModel: ForYouViewModel = .init(serviceLocator: serviceLocator)

    /// Shared SmartBriefingViewModel instance for the Smart Briefing card
    /// embedded in `HomeView`. Lives at the Coordinator level so its
    /// premium-status subscription persists across `HomeView` re-instantiations.
    lazy var smartBriefingViewModel: SmartBriefingViewModel = .init(serviceLocator: serviceLocator)

    /// Shared MediaViewModel instance
    lazy var mediaViewModel: MediaViewModel = .init(serviceLocator: serviceLocator)

    /// Shared FeedViewModel instance
    lazy var feedViewModel: FeedViewModel = .init(serviceLocator: serviceLocator)

    /// Shared BookmarksViewModel instance
    lazy var bookmarksViewModel: BookmarksViewModel = .init(serviceLocator: serviceLocator)

    /// Shared SearchViewModel instance
    lazy var searchViewModel: SearchViewModel = .init(serviceLocator: serviceLocator)

    /// Shared SettingsViewModel instance
    lazy var settingsViewModel: SettingsViewModel = .init(serviceLocator: serviceLocator)

    /// Shared PlaybackViewModel instance backing the global mini player.
    /// App-lifetime so playback UI survives every navigation change.
    lazy var playbackViewModel: PlaybackViewModel = .init(serviceLocator: serviceLocator)
}

/**
 * Builds the view for a `Page` destination, owning the view wiring that
 * previously lived inline in `Coordinator`.
 *
 * - Note: `coordinator` is weak because `Coordinator` owns the factory; the
 *   reference only feeds `ReadingHistoryNavigationRouter`, whose own
 *   coordinator reference is weak too.
 */
@MainActor
final class PageFactory {
    private let serviceLocator: ServiceLocator
    private weak var coordinator: Coordinator?
    private let push: (Page) -> Void

    init(serviceLocator: ServiceLocator, coordinator: Coordinator, push: @escaping (Page) -> Void) {
        self.serviceLocator = serviceLocator
        self.coordinator = coordinator
        self.push = push
    }

    @ViewBuilder
    func build(page: Page) -> some View {
        switch page {
        case let .articleDetail(article):
            ArticleDetailView(
                article: article,
                serviceLocator: serviceLocator,
                onRelatedArticleTapped: { [weak self] relatedArticle in
                    self?.push(.articleDetail(relatedArticle))
                },
            )

        case let .mediaDetail(article):
            MediaDetailView(article: article, serviceLocator: serviceLocator)

        case .settings:
            SettingsView(serviceLocator: serviceLocator)

        case .readingHistory:
            ReadingHistoryView(
                router: ReadingHistoryNavigationRouter(coordinator: coordinator),
                viewModel: ReadingHistoryViewModel(serviceLocator: serviceLocator),
            )

        case .forYouSettings:
            ForYouSettingsView(
                viewModel: ForYouSettingsViewModel(serviceLocator: serviceLocator),
            )
        }
    }
}

/**
 * Central navigation coordinator managing per-tab `NavigationPath`s and
 * building views.
 *
 * This coordinator serves as the single source of truth for all navigation
 * state in the app. Each tab maintains its own independent `NavigationPath`,
 * ensuring navigation isolation between tabs.
 *
 * ## Usage
 * ```swift
 * // Push a page onto the current tab's stack
 * coordinator.push(page: .articleDetail(article))
 *
 * // Push a page onto a specific tab's stack
 * coordinator.push(page: .settings, in: .home)
 *
 * // Switch tabs and optionally push a page
 * coordinator.switchTab(to: .search)
 * ```
 */
@MainActor
final class Coordinator: ObservableObject {
    // MARK: - Published Properties

    /// Currently selected tab
    @Published var selectedTab: AppTab = .home

    /// Per-tab navigation paths.
    @Published private var paths: [AppTab: NavigationPath] = [
        .home: NavigationPath(),
        .media: NavigationPath(),
        .feed: NavigationPath(),
        .bookmarks: NavigationPath(),
        .search: NavigationPath(),
    ]

    // MARK: - Dependencies

    /// Service locator for dependency injection
    let serviceLocator: ServiceLocator

    /// App-lifetime view-model registry
    let viewModels: CoordinatorViewModels

    /// Page -> view builder
    private lazy var pageFactory = PageFactory(
        serviceLocator: serviceLocator,
        coordinator: self,
        push: { [weak self] page in self?.push(page: page) },
    )

    // MARK: - Initialization

    /// Creates a coordinator with the given service locator.
    /// - Parameter serviceLocator: The service locator for dependency injection
    init(serviceLocator: ServiceLocator) {
        self.serviceLocator = serviceLocator
        viewModels = CoordinatorViewModels(serviceLocator: serviceLocator)
    }

    // MARK: - Navigation Actions

    /// Current navigation path for a tab (read-only convenience).
    func path(for tab: AppTab) -> NavigationPath {
        paths[tab] ?? NavigationPath()
    }

    /// Binding to a tab's navigation path for `NavigationStack(path:)`.
    func pathBinding(for tab: AppTab) -> Binding<NavigationPath> {
        Binding(
            get: { [weak self] in self?.paths[tab] ?? NavigationPath() },
            set: { [weak self] path in self?.paths[tab] = path },
        )
    }

    /// Pushes a page onto the navigation stack.
    /// - Parameters:
    ///   - page: The destination page to push
    ///   - tab: The tab to push onto (defaults to current tab)
    func push(page: Page, in tab: AppTab? = nil) {
        let targetTab = tab ?? selectedTab
        paths[targetTab, default: NavigationPath()].append(page)
    }

    /// Pops the top page from the current tab's navigation stack.
    func pop() {
        if !paths[selectedTab, default: NavigationPath()].isEmpty {
            paths[selectedTab]?.removeLast()
        }
    }

    /// Pops to the root of the specified tab's navigation stack.
    /// - Parameter tab: The tab to pop to root (defaults to current tab)
    func popToRoot(in tab: AppTab? = nil) {
        paths[tab ?? selectedTab] = NavigationPath()
    }

    /// Switches to a different tab and optionally pops to root.
    /// - Parameters:
    ///   - tab: The tab to switch to
    ///   - popToRoot: Whether to pop to root after switching (defaults to false)
    func switchTab(to tab: AppTab, popToRoot: Bool = false) {
        selectedTab = tab
        if popToRoot {
            self.popToRoot(in: tab)
        }
    }

    // MARK: - View Builder

    /// Builds the view for a given page destination.
    /// - Parameter page: The page to build
    /// - Returns: The corresponding SwiftUI view
    func build(page: Page) -> some View {
        pageFactory.build(page: page)
    }
}
