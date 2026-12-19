import Combine
import EntropyCore
import SwiftUI

/// Root SwiftUI view that wires the Coordinator into the UI.
///
/// This view hosts a TabView with each tab having its own NavigationStack
/// bound to the coordinator's per-tab NavigationPath. This ensures navigation
/// isolation between tabs while maintaining centralized navigation control.
struct CoordinatorView: View {
    private enum Constants {
        static var offline: String {
            AppLocalization.localized("accessibility.offline")
        }

        static var online: String {
            AppLocalization.localized("accessibility.online")
        }

        /// Lifts the mini player above the floating tab bar in compact layouts.
        static let miniPlayerTabBarClearance: CGFloat = 56
    }

    @StateObject private var coordinator: Coordinator
    @StateObject private var themeManager = ThemeManager.shared
    @ObservedObject private var appLocalization = AppLocalization.shared
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isOffline = false

    private let networkMonitor: NetworkMonitorService?

    /// Creates the view with an injected ServiceLocator.
    /// - Parameter serviceLocator: Shared dependency resolver for the app
    init(serviceLocator: ServiceLocator) {
        _coordinator = StateObject(wrappedValue: Coordinator(serviceLocator: serviceLocator))
        networkMonitor = try? serviceLocator.retrieve(NetworkMonitorService.self)
    }

    var body: some View {
        VStack(spacing: 0) {
            if isOffline {
                OfflineBannerView()
            }

            ZStack(alignment: .bottom) {
                if horizontalSizeClass == .regular {
                    regularLayout
                } else {
                    compactLayout
                }

                MiniPlayerView(viewModel: coordinator.viewModels.playbackViewModel)
                    .frame(maxWidth: horizontalSizeClass == .regular ? 480 : .infinity)
                    .padding(.horizontal, Spacing.sm)
                    .padding(
                        .bottom,
                        horizontalSizeClass == .regular ? Spacing.sm : Constants.miniPlayerTabBarClearance,
                    )
            }
        }
        .animation(.easeInOut(duration: 0.3), value: isOffline)
        .onReceive(
            networkMonitor?.isConnectedPublisher ?? Just(true).eraseToAnyPublisher(),
        ) { connected in
            let wasOffline = isOffline
            isOffline = !connected
            if !connected, !wasOffline {
                AccessibilityNotification.Announcement(Constants.offline).post()
            } else if connected, wasOffline {
                AccessibilityNotification.Announcement(Constants.online).post()
            }
        }
    }

    private var compactLayout: some View {
        AnimatedTabView(selection: $coordinator.selectedTab) {
            Tab(appLocalization.localized("tab.home"), systemImage: AppTab.home.symbolImage, value: .home) {
                NavigationStack(path: coordinator.pathBinding(for: .home)) {
                    HomeView(
                        router: HomeNavigationRouter(coordinator: coordinator),
                        viewModel: coordinator.viewModels.homeViewModel,
                        forYouViewModel: coordinator.viewModels.forYouViewModel,
                        smartBriefingViewModel: coordinator.viewModels.smartBriefingViewModel,
                    )
                    .navigationDestination(for: Page.self) { page in
                        coordinator.build(page: page)
                    }
                }
            }

            Tab(appLocalization.localized("tab.media"), systemImage: AppTab.media.symbolImage, value: .media) {
                NavigationStack(path: coordinator.pathBinding(for: .media)) {
                    MediaView(
                        router: MediaNavigationRouter(coordinator: coordinator),
                        viewModel: coordinator.viewModels.mediaViewModel,
                    )
                    .navigationDestination(for: Page.self) { page in
                        coordinator.build(page: page)
                    }
                }
            }

            Tab(appLocalization.localized("tab.feed"), systemImage: AppTab.feed.symbolImage, value: .feed) {
                NavigationStack(path: coordinator.pathBinding(for: .feed)) {
                    FeedView(
                        router: FeedNavigationRouter(coordinator: coordinator),
                        viewModel: coordinator.viewModels.feedViewModel,
                        serviceLocator: coordinator.serviceLocator,
                    )
                    .navigationDestination(for: Page.self) { page in
                        coordinator.build(page: page)
                    }
                }
            }

            Tab(
                appLocalization.localized("tab.bookmarks"),
                systemImage: AppTab.bookmarks.symbolImage,
                value: .bookmarks,
            ) {
                NavigationStack(path: coordinator.pathBinding(for: .bookmarks)) {
                    BookmarksView(
                        router: BookmarksNavigationRouter(coordinator: coordinator),
                        viewModel: coordinator.viewModels.bookmarksViewModel,
                    )
                    .navigationDestination(for: Page.self) { page in
                        coordinator.build(page: page)
                    }
                }
            }

            Tab(
                appLocalization.localized("tab.search"),
                systemImage: AppTab.search.symbolImage,
                value: .search,
            ) {
                NavigationStack(path: coordinator.pathBinding(for: .search)) {
                    SearchView(
                        router: SearchNavigationRouter(coordinator: coordinator),
                        viewModel: coordinator.viewModels.searchViewModel,
                    )
                    .navigationDestination(for: Page.self) { page in
                        coordinator.build(page: page)
                    }
                }
            }
        } effects: { tab in
            tab.symbolEffect
        }
        .preferredColorScheme(themeManager.colorScheme)
        .onChange(of: coordinator.selectedTab) { _, _ in
            HapticManager.shared.tabChange()
        }
        .onAppear {
            setupDeeplinkRouter()
        }
    }

    private var regularLayout: some View {
        NavigationSplitView {
            SidebarContentView(selectedTab: $coordinator.selectedTab)
        } detail: {
            AdaptiveDetailStack(coordinator: coordinator)
        }
        .preferredColorScheme(themeManager.colorScheme)
        .onChange(of: coordinator.selectedTab) { _, _ in
            HapticManager.shared.tabChange()
        }
        .onAppear {
            setupDeeplinkRouter()
        }
    }

    /// Posts a notification to make the coordinator available for deeplink routing.
    private func setupDeeplinkRouter() {
        NotificationCenter.default.post(
            name: .coordinatorDidBecomeAvailable,
            object: coordinator,
        )
    }
}

#Preview {
    CoordinatorView(serviceLocator: .preview)
        .preferredColorScheme(.dark)
}
