import SwiftUI

/// Detail column for the regular-width `NavigationSplitView` layout.
///
/// Switches on `coordinator.selectedTab` to render the matching root view
/// inside its own `NavigationStack`, preserving the per-tab `NavigationPath`
/// and `.navigationDestination(for: Page.self)` wiring used on compact width.
struct AdaptiveDetailStack: View {
    @ObservedObject var coordinator: Coordinator

    var body: some View {
        switch coordinator.selectedTab {
        case .home:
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

        case .media:
            NavigationStack(path: coordinator.pathBinding(for: .media)) {
                MediaView(
                    router: MediaNavigationRouter(coordinator: coordinator),
                    viewModel: coordinator.viewModels.mediaViewModel,
                )
                .navigationDestination(for: Page.self) { page in
                    coordinator.build(page: page)
                }
            }

        case .feed:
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

        case .bookmarks:
            NavigationStack(path: coordinator.pathBinding(for: .bookmarks)) {
                BookmarksView(
                    router: BookmarksNavigationRouter(coordinator: coordinator),
                    viewModel: coordinator.viewModels.bookmarksViewModel,
                )
                .navigationDestination(for: Page.self) { page in
                    coordinator.build(page: page)
                }
            }

        case .search:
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
    }
}
