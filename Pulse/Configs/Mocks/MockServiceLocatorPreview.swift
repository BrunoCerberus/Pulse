import EntropyCore
import Foundation

/// Pre-wired `ServiceLocator`s for SwiftUI previews and tests.
extension ServiceLocator {
    @MainActor static var preview: ServiceLocator {
        let locator = ServiceLocator()
        locator.register(NetworkMonitorService.self, instance: MockNetworkMonitorService())
        locator.register(NewsService.self, instance: MockNewsService())
        locator.register(SearchService.self, instance: MockSearchService())
        locator.register(BookmarksService.self, instance: MockBookmarksService())
        locator.register(SettingsService.self, instance: MockSettingsService())
        locator.register(StorageService.self, instance: MockStorageService())
        locator.register(MediaService.self, instance: MockMediaService())
        locator.register(StoreKitService.self, instance: MockStoreKitService())
        locator.register(RemoteConfigService.self, instance: MockRemoteConfigService())
        locator.register(LLMService.self, instance: MockLLMService())
        locator.register(SummarizationService.self, instance: MockSummarizationService())
        locator.register(FeedService.self, instance: MockFeedService())
        locator.register(AppLockService.self, instance: MockAppLockService())
        locator.register(AnalyticsService.self, instance: MockAnalyticsService())
        locator.register(TextToSpeechService.self, instance: MockTextToSpeechService())
        locator.register(NotificationService.self, instance: MockNotificationService())
        locator.register(OnboardingService.self, instance: MockOnboardingService(hasCompletedOnboarding: true))
        locator.register(EngagementEventsService.self, instance: MockEngagementEventsService())
        locator.register(InterestProfileService.self, instance: MockInterestProfileService())
        locator.register(TopicExtractionService.self, instance: MockTopicExtractionService())
        locator.register(ForYouService.self, instance: MockForYouService())

        // Auth service with mock signed-in user
        let mockAuth = MockAuthService()
        mockAuth.simulateSignedIn(.mock)
        locator.register(AuthService.self, instance: mockAuth)

        return locator
    }

    @MainActor static var previewUnauthenticated: ServiceLocator {
        let locator = ServiceLocator()
        locator.register(NetworkMonitorService.self, instance: MockNetworkMonitorService())
        locator.register(NewsService.self, instance: MockNewsService())
        locator.register(SearchService.self, instance: MockSearchService())
        locator.register(BookmarksService.self, instance: MockBookmarksService())
        locator.register(SettingsService.self, instance: MockSettingsService())
        locator.register(StorageService.self, instance: MockStorageService())
        locator.register(StoreKitService.self, instance: MockStoreKitService())
        locator.register(RemoteConfigService.self, instance: MockRemoteConfigService())
        locator.register(LLMService.self, instance: MockLLMService())
        locator.register(SummarizationService.self, instance: MockSummarizationService())
        locator.register(FeedService.self, instance: MockFeedService())
        locator.register(AuthService.self, instance: MockAuthService())
        locator.register(AppLockService.self, instance: MockAppLockService())
        locator.register(AnalyticsService.self, instance: MockAnalyticsService())
        locator.register(TextToSpeechService.self, instance: MockTextToSpeechService())
        locator.register(NotificationService.self, instance: MockNotificationService())
        locator.register(OnboardingService.self, instance: MockOnboardingService(hasCompletedOnboarding: true))
        locator.register(EngagementEventsService.self, instance: MockEngagementEventsService())
        locator.register(InterestProfileService.self, instance: MockInterestProfileService())
        locator.register(TopicExtractionService.self, instance: MockTopicExtractionService())
        locator.register(ForYouService.self, instance: MockForYouService())
        return locator
    }
}
