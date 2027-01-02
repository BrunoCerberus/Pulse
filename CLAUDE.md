# Pulse — Claude Code Instructions

iOS news aggregation app. **Unidirectional Data Flow + Clean Architecture**, Combine reactive. Fetches from a self-hosted **Supabase** backend (Go RSS worker, `pulse-backend`).

## Architecture

```
View (SwiftUI, @ObservedObject)
  ↓ handle(event:)        ↑ @Published viewState
ViewModel (CombineViewModel)
  · EventActionMap: ViewEvent → DomainAction
  · Reducer: DomainState → ViewState
  ↓ dispatch(action:)     ↑ statePublisher
DomainInteractor (CombineInteractor)
  · CurrentValueSubject<DomainState, Never>
  ↓                       ↑
Service Layer (protocol + Live/Mock)
  ↓                       ↑
Network (EntropyCore) + Storage (SwiftData + CloudKit)
```

Core protocols from **`EntropyCore`**: `CombineViewModel`, `CombineInteractor`, `ViewStateReducing`, `DomainEventActionMap`, `ServiceLocator`. Design-system primitives (`Spacing`, `Typography`, `CornerRadius`, `HapticManager`, `Logger`) also come from EntropyCore — new files need `import EntropyCore`.

### DI: ServiceLocator

Registered once in `PulseSceneDelegate.registerLiveServices()` and passed by instance. Components take a single `ServiceLocator` in `init`. Tests register mocks on a fresh locator.

### Navigation: Coordinator + Router, size-class adaptive

- `CoordinatorView` swaps on `horizontalSizeClass`: compact → `AnimatedTabView`; regular → `NavigationSplitView { SidebarContentView } detail: { AdaptiveDetailStack }`.
- `@MainActor Coordinator` owns per-tab `NavigationPath`s, `selectedTab`, and `build(page:)`.
- Views are generic over their router: `HomeView<R: HomeNavigationRouter>`.
- `DeeplinkRouter` routes URL schemes through the `Coordinator`.

## Project Structure

```
Pulse/
├── Pulse/                        # app source
│   ├── Authentication/           # Firebase (Google + Apple), deleteAccount
│   ├── Home/  Media/  MediaDetail/  Search/  Settings/
│   ├── Feed/                     # AI Daily Digest (Premium)
│   ├── Digest/                   # On-device LLM (Gemma 3 1B via SwiftLlama)
│   ├── Summarization/            # Article summarization (Premium)
│   ├── ArticleDetail/            # Article + related articles; TTS lives in Playback/
│   │   └── LiveActivities/       # TTSActivityAttributes, TTSLiveActivityController
│   ├── Playback/                 # Global playback queue: TTS + Morning Briefing narration + mini player
│   ├── Intents/                  # AppIntents + PulseAppShortcuts
│   ├── QuickActions/             # Home-screen long-press shortcuts
│   ├── SharedURL/                # Drains Share Extension App Group queue
│   ├── Bookmarks/  ReadingHistory/
│   ├── ForYou/                   # Personalized carousel (embedded in Home)
│   ├── ForYouSettings/           # User controls for personalization
│   ├── SmartBriefing/            # On-demand personalized audio playlist (Premium, embedded in Home)
│   ├── Personalization/          # On-device topic extraction + engagement signals
│   ├── Notifications/  AppLock/  Onboarding/  Paywall/  SplashScreen/
│   ├── CloudSync/                # CloudKit lifecycle (no UI)
│   ├── Resources/                # Models/ — local .gguf excluded from the app bundle (rule 44)
│   ├── Documentation.docc/       # DocC bundle
│   └── Configs/
│       ├── Navigation/           # Coordinator, Page, CoordinatorView, DeeplinkRouter
│       ├── DesignSystem/         # Liquid Glass components, DynamicTypeHelpers
│       ├── Models/               # Article, NewsCategory
│       ├── AI/                   # PromptSanitizer (untrusted-text → LLM prompt gate)
│       ├── Networking/           # APIKeys, Supabase, RemoteConfig, NetworkMonitor, SafeMediaURL
│       ├── Storage/              # SwiftData + CloudKit private DB
│       ├── CloudSync/            # CloudSyncService
│       ├── Analytics/            # Firebase Analytics + Crashlytics
│       ├── Mocks/                # Mock services for tests
│       └── Widget/
├── PulseWidgetExtension/         # WidgetKit + TTSLiveActivity
├── PulseWidgetExtensionTests/
├── PulseShareExtension/          # public.url → SharedURLQueue
├── PulseTests/  PulseUITests/  PulseSnapshotTests/
```

`ThemeManager`, `AppLocalization`, `DeeplinkManager`, `LegalURLs`, `Localizable`, `NotificationDeeplinkParser`, and `TestEnvironment` live at the top level of `Pulse/Configs/` (not in subfolders).

## Critical Conventions

**Before changing code, check `AGENTS.md`** — it holds the full numbered rule set (concurrency, CloudKit, privacy CI, security review, Catalyst, sign-out wipe, anonymous sign-in, etc.) and is not preloaded here to save context. The two rules that crash the app if skipped:

- **Swift 6.2 concurrency** — every `.sink` in a `@MainActor` interactor mutating `stateSubject.value` **must** precede it with `.receive(on: DispatchQueue.main)` (services deliver off-main) or it crashes `_dispatch_assert_queue_fail`. `UncheckedSendableBox` / `WeakRef<T>` (in `CombineAsyncBridge.swift`) replace raw `Task` capture / `[weak self]` in `sending` closures.
- **Liquid Glass only** — `.glassEffect`, `GlassEffectContainer`, `.buttonStyle(.glassProminent)`. No legacy `.ultraThinMaterial`/`.regularMaterial` (narrow exceptions in AGENTS.md #21).

Both are enforced in CI and will fail a PR: the sink rule by `scripts/check-mainactor-sinks.py` (Code Quality job), the material bans by `custom_rules` in `.swiftlint.yml`. CI also blocks on any first-party compiler warning, on overall coverage dropping >1pt below master, on the Release app growing >10% past master, and on the test count dropping >2% below master (the three ratchets). Run them locally with `python3 scripts/check-mainactor-sinks.py .` and `make lint` — AGENTS.md rule 42 has the full picture.

## Key Files

| Area | File | Purpose |
|------|------|---------|
| **Auth** | `LiveAuthService.swift`, `LiveAuthService+Anonymous.swift`, `AuthenticationManager.swift`, `RootView.swift`, `SignInView.swift` | Google/Apple sign-in, `deleteAccount(presenting:)` reauth; `+Anonymous` = reviewer-only path; auth-gated root |
| **Nav** | `Coordinator.swift`, `CoordinatorView.swift`, `SidebarContentView.swift`, `AdaptiveDetailStack.swift`, `Page.swift`, `DeeplinkRouter.swift` | Size-class adaptive root + tab paths |
| **Backend** | `SupabaseAPI.swift`, `SupabaseConfig.swift`, `SupabaseModels.swift` | REST endpoints, `?language=eq.<lang>` |
| **Cache/Offline** | `CachingNewsService.swift`, `CachingMediaService.swift`, `ContentCacheStore.swift`, `DiskContentCacheStore.swift`, `TieredCacheEngine.swift`, `NetworkResilience.swift`, `NetworkMonitorService.swift`, `PulseError.swift`, `OfflineBannerView.swift` | L1+L2 + resilience + offline banner |
| **Concurrency** | `CombineAsyncBridge.swift` | `UncheckedSendableBox`, `WeakRef` |
| **Localization** | `AppLocalization.swift`, `ContentLanguage.swift`, `{en,pt,es}.lproj/Localizable.strings` | `@MainActor` singleton, `nonisolated localized()` |
| **Storage** | `StorageService.swift`, `LiveStorageService.swift`, `ReadArticle.swift` | SwiftData + CloudKit private DB |
| **CloudSync** | `CloudSyncService.swift`, `LiveCloudSyncService.swift`, `CloudSyncDomainInteractor.swift`, `CloudSyncNotifications.swift` | Bridges `NSPersistentCloudKitContainer.eventChangedNotification` + `CKAccountChanged` into Combine |
| **LLM** | `LLMService.swift`, `LiveLLMService.swift`, `LLMModelManager.swift`, `LLMConfiguration.swift` | SwiftLlama, pinned thread + CFRunLoop, Metal 32 GPU layers |
| **StoreKit** | `StoreKitService.swift`, `LiveStoreKitService.swift`, `MockStoreKitService.swift`, `PremiumGateView.swift` (has `PremiumFeature` enum), `PaywallView.swift` | StoreKit 2; `MOCK_PREMIUM` env var for UI tests |
| **Playback** | `PlaybackQueueService.swift`, `LivePlaybackQueueService.swift`, `TextToSpeechService.swift`, `LiveTextToSpeechService.swift`, `NowPlayingController.swift`, `PlaybackDomainInteractor.swift`, `PlaybackViewModel.swift`, `MiniPlayerView.swift`, `PlaybackQueueSheet.swift`, `SpeechTextBuilder.swift` | Global playback queue (single-article "Listen" + Premium Morning Briefing digest→For-You narration); `AVSpeechSynthesizer` + Now Playing + remote commands; app-lifetime instance owned by `Coordinator.playbackViewModel` |
| **Live Activities** | `TTSActivityAttributes.swift`, `TTSLiveActivityController.swift`, `TTSLockScreenView.swift`, `PulseWidgetExtension/LiveActivities/TTSLiveActivity.swift` | Driven by `LivePlaybackQueueService` in lockstep with the playback queue |
| **Morning Briefing** | `LiveNotificationService.swift` (`Notifications/API/`), `MorningBriefingPrefetcher.swift`, `BriefingCacheService.swift` (`Feed/API/`) | Daily local notification (`UNCalendarNotificationTrigger`, not `BGTaskScheduler`) opening `pulse://briefing`; foreground prefetch pre-generates the digest so playback starts instantly; Premium-gated via the existing `.dailyDigest` entitlement |
| **Smart Briefing** | `SmartBriefingDomainInteractor(+Build).swift`, `SmartBriefingQueueBuilder.swift`, `SmartBriefingCacheService.swift`, `SmartBriefingViewModel.swift`, `SmartBriefingCardView.swift` | On-demand personalized audio playlist (no digest text): reuses `ForYouService.scoredArticles` for ranking and hands off to the same `PlaybackQueueService` (`mode: .briefing`) as Morning Briefing; "since last briefing" scoping is a client-side `publishedAt` cutoff, widening to all-unread on an empty result; gated by the standalone `.audioBriefing` entitlement, card hidden entirely (not upsold) for non-premium users |
| **Share Ext** | `PulseShareExtension/{ShareViewController,ShareRootView,SharedURLQueue}.swift`, `SharedURLImportService.swift`, `LiveSharedURLImportService.swift` | `public.url` → App Group queue → `pulse://shared` |
| **Intents / QA** | `Pulse/Intents/*.swift`, `PulseAppShortcuts.swift`, `QuickActionType.swift`, `QuickActionHandler.swift` | Route via `DeeplinkManager`; titles registered at scene-connect |
| **Analytics** | `AnalyticsService.swift`, `LiveAnalyticsService.swift`, `MockAnalyticsService.swift` | Firebase events + Crashlytics breadcrumbs |
| **Security** | `LiveAppLockService.swift`, `APIKeysProvider.swift`, `PromptSanitizer.swift` (`Configs/AI/`), `SafeMediaURL.swift` (`Configs/Networking/`), `YouTubeVideoID.swift` (`Configs/Networking/`), `PrivacyInfo.xcprivacy` | App lock; Keychain key storage; RSS→LLM prompt-injection gate; HTTPS-only media/article URL gate; host-checked YouTube ID extraction |
| **For You** | `ForYouDomainInteractor.swift`, `ForYouViewModel.swift`, `ForYouCarouselView.swift`, `ArticleScorer.swift`, `LiveForYouService.swift` | Personalized carousel in `HomeView`; on-device scoring |
| **Personalization** | `LiveTopicExtractionService.swift`, `LiveInterestProfileService.swift`, `LiveEngagementEventsService.swift`, `InterestTopicModel.swift`, `PendingEngagementEvent.swift`, `TopicExtractionDrainer.swift` | On-device topic extraction, interest profile, engagement signals (non-CloudKit container) |
| **For You Settings** | `ForYouSettingsDomainInteractor.swift`, `ForYouSettingsViewModel.swift`, `ForYouSettingsView.swift` | User controls for personalization |

## Commands

```bash
make help | init                          # list targets; init bootstraps Homebrew/Mint/SwiftFormat/SwiftLint
make setup                              # resolve Swift packages
make build | build-release
make test | test-unit | test-ui | test-snapshot | test-debug
make lint | format
make coverage | coverage-report | coverage-badge
make deeplink-test | clean | clean-packages | docs | xcode
make bump-{patch,minor,major}
```

New source files land in the target automatically: each target's directory is a synchronized folder in `Pulse.xcodeproj/project.xcproj` (Xcode 27 JSON format).

The CI-only gates have no `make` target — run them directly: `python3 scripts/check-mainactor-sinks.py .` (add `--self-test` to check the checker), `python3 scripts/check-localization-parity.py .`, `python3 scripts/check-localization-completeness.py .`, `python3 scripts/check-localization-usage.py .` (add `--self-test`), `python3 scripts/check-orphan-snapshots.py .` (add `--self-test`), `python3 scripts/check-a11y-audit-coverage.py .`, `python3 scripts/check-doc-references.py .` (add `--self-test`), `python3 scripts/check-test-selectors.py .` (add `--self-test`), and `python3 scripts/check-build-warnings.py <build.log> .` against a log from `xcodebuild build-for-testing` (plain `build` skips the test targets, where warnings hide). Three CI helper scripts are self-testing only — `python3 scripts/{run-ios-test-suite,check-job-results,render-ci-timing}.py --self-test`. The coverage / app-size / test-count ratchets and the SPM dependency review run only in CI — they need the last successful master run's baseline artifacts.

Slash commands: `/test*`, `/coverage`, `/build*`, `/run`, `/setup`, `/clean`, `/lint`, `/format`, `/fix-packages`, `/push`, `/pr`, `/reset`, plus the `/pulse:*` scaffold/codegen group (`scaffold-feature`, `create-feature`, `gen-view`, `gen-viewmodel`, `gen-domain-interactor`, …).

## API Keys

- **Supabase** (`SupabaseConfig.swift`) — only `SUPABASE_URL`, resolved **Remote Config** (non-empty check) → `SUPABASE_URL` **env var** (`#if DEBUG` only). No Keychain fallback and **no anon key** — the Edge Functions API is public/unauthenticated, so Release builds use Remote Config only.
- **Legacy API-key keychain identifier** (`APIKeysProvider.swift`) — the NewsAPI/GNews resolution chain was removed with the NewsAPI transport. Only `APIKeysProvider.keychainService` remains, used by `UserDataWiper.clearAllUserData()` to wipe stale keychain entries left by older builds.

## Deeplinks

| URL | |
|---|---|
| `pulse://home` / `media` / `feed` / `bookmarks` / `search` / `settings` | tabs |
| `pulse://search?q=query` | search with query |
| `pulse://article?id=path/to/article` | specific article |
| `pulse://media?type=video` (or `podcast`) | media tab filtered by type |
| `pulse://shared` | drain Share Extension queue |
| `pulse://briefing` | switch to Feed and start playing the Morning Briefing |
| `pulse://category?name=<category>` | **deprecated** — redirects to home tab |

**Push payloads:**
- `{"deeplink": "pulse://..."}` *(recommended)*
- `{"articleID": "world/2024/..."}` *(legacy shorthand)*
- `{"deeplinkType": "search|article|home|feed|bookmarks|settings|briefing", "deeplinkQuery": "...", "deeplinkId": "..."}`

## Troubleshooting

| Symptom | Fix |
|---|---|
| Build fails | `make clean && make build` |
| Package resolution | `make clean-packages && make setup` |
| Test timeouts | check async waits in `.sink` / `Task.sleep` |
| Snapshot mismatch | re-record from CI's xcresult renders (runtime pinned by `SNAPSHOT_OS` in `scripts/run-ios-test-suite.py`); never lower precision |
| Service not found | verify `PulseSceneDelegate.registerLiveServices()` |
