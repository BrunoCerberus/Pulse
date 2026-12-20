import EntropyCore
import Foundation

/**
 * Composition root: registers every app service into the `ServiceLocator`.
 *
 * Extracted from `PulseSceneDelegate` so the scene delegate stays focused on
 * window/scene lifecycle while the registration graph is unit-testable and
 * reviewable in one place.
 */
@MainActor
struct ServiceRegistry {
    let serviceLocator: ServiceLocator

    /// Registers services for the current environment (mock vs. live).
    func register() {
        #if DEBUG
            if TestEnvironment.isRunningTests {
                registerMockServices()
            } else {
                registerLiveServices()
            }
        #else
            registerLiveServices()
        #endif
    }

    #if DEBUG
        private func registerMockServices() {
            serviceLocator.register(StorageService.self, instance: MockStorageService())
            serviceLocator.register(NewsService.self, instance: MockNewsService())
            serviceLocator.register(SearchService.self, instance: MockSearchService())
            serviceLocator.register(BookmarksService.self, instance: MockBookmarksService())
            serviceLocator.register(SettingsService.self, instance: MockSettingsService())
            serviceLocator.register(LLMService.self, instance: MockLLMService())
            serviceLocator.register(SummarizationService.self, instance: MockSummarizationService())
            serviceLocator.register(FeedService.self, instance: MockFeedService.withSampleData())
            serviceLocator.register(MediaService.self, instance: MockMediaService())

            // Check for MOCK_PREMIUM environment variable to control premium status in UI tests
            let isPremium = ProcessInfo.processInfo.environment["MOCK_PREMIUM"] == "1"
            serviceLocator.register(StoreKitService.self, instance: MockStoreKitService(isPremium: isPremium))

            serviceLocator.register(RemoteConfigService.self, instance: MockRemoteConfigService())
            serviceLocator.register(AuthService.self, instance: MockAuthService())
            serviceLocator.register(AppLockService.self, instance: MockAppLockService())
            serviceLocator.register(AnalyticsService.self, instance: MockAnalyticsService())
            serviceLocator.register(TextToSpeechService.self, instance: MockTextToSpeechService())
            serviceLocator.register(PlaybackQueueService.self, instance: MockPlaybackQueueService())
            serviceLocator.register(NotificationService.self, instance: MockNotificationService())
            serviceLocator.register(SharedURLImportService.self, instance: MockSharedURLImportService())
            serviceLocator.register(CloudSyncService.self, instance: MockCloudSyncService())
            serviceLocator.register(EngagementEventsService.self, instance: MockEngagementEventsService())
            serviceLocator.register(InterestProfileService.self, instance: MockInterestProfileService())
            serviceLocator.register(TopicExtractionService.self, instance: MockTopicExtractionService())
            serviceLocator.register(ForYouService.self, instance: MockForYouService())
            serviceLocator.register(BriefingCacheService.self, instance: MockBriefingCacheService())
            serviceLocator.register(SmartBriefingCacheService.self, instance: MockSmartBriefingCacheService())
            let mockOnboarding = MockOnboardingService(hasCompletedOnboarding: true)
            serviceLocator.register(OnboardingService.self, instance: mockOnboarding)
        }
    #endif

    private func registerLiveServices() {
        // Register and configure Remote Config service first
        let remoteConfigService = LiveRemoteConfigService()
        serviceLocator.register(RemoteConfigService.self, instance: remoteConfigService)
        SupabaseConfig.configure(with: remoteConfigService)

        // Fetch Remote Config values (fire-and-forget, fallbacks work until ready)
        fetchRemoteConfig(remoteConfigService)

        // Register base services first
        let storageService = LiveStorageService()
        serviceLocator.register(StorageService.self, instance: storageService)

        // CloudKit sync observer wrapping SwiftData's private-database sync
        let cloudSyncService = LiveCloudSyncService()
        serviceLocator.register(CloudSyncService.self, instance: cloudSyncService)

        // Network monitor for offline detection
        let networkMonitor = LiveNetworkMonitorService()
        serviceLocator.register(NetworkMonitorService.self, instance: networkMonitor)

        // All Live services use Supabase backend
        // Supabase backend provides RSS-aggregated articles with high-res images and full content
        registerCachingServices(networkMonitor: networkMonitor)

        serviceLocator.register(SearchService.self, instance: LiveSearchService())
        serviceLocator.register(StoreKitService.self, instance: LiveStoreKitService())
        let llmService = LiveLLMService()
        serviceLocator.register(LLMService.self, instance: llmService)
        serviceLocator.register(SummarizationService.self, instance: LiveSummarizationService())
        serviceLocator.register(FeedService.self, instance: LiveFeedService(llmService: llmService))

        // Register services that depend on StorageService
        serviceLocator.register(BookmarksService.self, instance: LiveBookmarksService(storageService: storageService))
        serviceLocator.register(SettingsService.self, instance: LiveSettingsService(storageService: storageService))

        serviceLocator.register(AuthService.self, instance: LiveAuthService())
        serviceLocator.register(AppLockService.self, instance: LiveAppLockService())
        serviceLocator.register(AnalyticsService.self, instance: LiveAnalyticsService())
        serviceLocator.register(OnboardingService.self, instance: LiveOnboardingService())
        serviceLocator.register(EngagementEventsService.self, instance: LiveEngagementEventsService())
        let ttsService = LiveTextToSpeechService()
        serviceLocator.register(TextToSpeechService.self, instance: ttsService)
        serviceLocator.register(
            PlaybackQueueService.self,
            instance: LivePlaybackQueueService(
                ttsService: ttsService,
                analyticsService: serviceLocator.require(AnalyticsService.self),
                engagementEventsService: serviceLocator.require(EngagementEventsService.self),
            ),
        )
        serviceLocator.register(NotificationService.self, instance: LiveNotificationService.shared)
        serviceLocator.register(SharedURLImportService.self, instance: LiveSharedURLImportService())
        registerPersonalizationServices(storageService: storageService)
        serviceLocator.register(BriefingCacheService.self, instance: LiveBriefingCacheService())
        serviceLocator.register(SmartBriefingCacheService.self, instance: LiveSmartBriefingCacheService())
    }

    /// Registers the personalization services: the CloudKit-synced interest
    /// profile, the on-device topic extractor, and the For You scorer.
    private func registerPersonalizationServices(storageService: LiveStorageService) {
        serviceLocator.register(
            InterestProfileService.self,
            instance: LiveInterestProfileService(modelContainer: storageService.modelContainer),
        )
        serviceLocator.register(
            TopicExtractionService.self,
            instance: LiveTopicExtractionService(llmService: serviceLocator.require(LLMService.self)),
        )
        serviceLocator.register(
            ForYouService.self,
            instance: LiveForYouService(
                profileService: serviceLocator.require(InterestProfileService.self),
                storageService: storageService,
            ),
        )
    }

    /// Registers the two Supabase-backed caching services. They share a single
    /// L2 disk store: both point at the same cache directory, so they MUST
    /// share one instance to serialize filesystem access (see
    /// `DiskContentCacheStore.ioQueue`).
    private func registerCachingServices(networkMonitor: NetworkMonitorService) {
        let diskCacheStore = DiskContentCacheStore()
        serviceLocator.register(
            NewsService.self,
            instance: CachingNewsService(
                wrapping: LiveNewsService(),
                diskCacheStore: diskCacheStore,
                networkMonitor: networkMonitor,
            ),
        )
        serviceLocator.register(
            MediaService.self,
            instance: CachingMediaService(
                wrapping: LiveMediaService(),
                diskCacheStore: diskCacheStore,
                networkMonitor: networkMonitor,
            ),
        )
    }

    private func fetchRemoteConfig(_ service: RemoteConfigService) {
        Task {
            do {
                try await service.fetchAndActivate()
            } catch {
                Logger.shared.service("Remote Config fetch failed: \(error)", level: .warning)
            }
        }
    }
}
