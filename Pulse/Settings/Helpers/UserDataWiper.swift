import EntropyCore
import Foundation

/**
 Owns the single-flight wipe of all local user data on sign-out and account
 deletion.

 Extracted from `SettingsViewModel` so the wipe can be reached from both the
 Settings flow and the `AuthenticationManager` auth-transition safety net
 without either one owning the implementation.

 The wipe is `static` and accepts every dependency it touches as a parameter
 so the caller can spawn a `Task` that holds the deps strongly without
 capturing `self`: after Firebase sign-out, `AuthenticationManager` flips
 state and `RootView` tears down the Coordinator, releasing
 `SettingsViewModel` before the Task body ever runs. A `[weak self]` Task
 would silently skip the cleanup, leaving orphaned PII.

 The wipe runs sequentially (not in parallel) to close the
 force-quit-between-delete-and-wipe window, and guards against overlapping
 runs so a second concurrent call returns immediately instead of tearing
 down the SwiftData container twice.
 */
@MainActor
enum UserDataWiper {
    /// UserDefaults key carrying the most recent partial-cleanup failure
    /// message. Read + cleared by `SignInView` so the user actually sees
    /// the error after auth-state flip.
    static let pendingCleanupErrorKey = UserDefaultsKeys.pendingCleanupError

    private static var isClearingUserData = false

    /// Writes the partial-cleanup error message both to the in-memory
    /// interactor state (best-effort - Settings may still be mounted) AND
    /// to UserDefaults under `pendingCleanupErrorKey` so `SignInView` can
    /// surface it after the auth-state flip has dismounted Settings.
    ///
    /// Without the UserDefaults persistence the alert is dead code on the
    /// happy-path: the moment `authService.signOut()` returns,
    /// `AuthenticationManager` publishes `.unauthenticated`, `RootView`
    /// swaps `CoordinatorView` → `SignInView`, and the SwiftUI binding
    /// that would have presented the alert is gone before this code runs.
    static func surfacePartialCleanupFailure(
        key: String,
        interactor: SettingsDomainInteractor,
        defaults: UserDefaults = .standard,
    ) {
        let message = AppLocalization.shared.localized(key)
        defaults.set(message, forKey: pendingCleanupErrorKey)
        interactor.dispatch(action: .setError(message))
    }

    /// Runs every cleanup step sequentially and returns the list of step
    /// identifiers that failed. Caller surfaces the list to the user.
    static func clearAllUserData(
        serviceLocator: ServiceLocator,
        themeManager: ThemeManager,
    ) async -> [String] {
        guard !isClearingUserData else {
            Logger.shared.service(
                "clearAllUserData already in progress; skipping re-entrant call",
                level: .debug,
            )
            return []
        }
        isClearingUserData = true
        defer { isClearingUserData = false }

        var failures: [String] = []

        // 0. Stop any active playback (single-article Listen or audio
        //    briefing) and any orphaned Live Activity so narration doesn't
        //    keep reading the signed-out user's queue.
        stopPlayback(serviceLocator: serviceLocator)

        // 1. Clear SwiftData (bookmarks, preferences, reading history), the
        //    CloudKit-synced interest profile, and the device-local
        //    engagement queue.
        let persistedFailures = await clearPersistedUserData(serviceLocator: serviceLocator)
        failures.append(contentsOf: persistedFailures)

        // 2. Clear news and media caches (L1 + L2)
        if let newsService = try? serviceLocator.retrieve(NewsService.self) {
            (newsService as? CachingNewsService)?.invalidateAllCaches()
        }
        if let mediaService = try? serviceLocator.retrieve(MediaService.self) {
            (mediaService as? CachingMediaService)?.invalidateAllCaches()
        }

        // 3. Clear app lock settings
        if let appLockService = try? serviceLocator.retrieve(AppLockService.self) {
            appLockService.isEnabled = false
            appLockService.hasPromptedFaceID = false
        }

        // 3a. Drop the cached Premium entitlement; StoreKit re-derives it for whoever signs in next.
        if let storeKitService = try? serviceLocator.retrieve(StoreKitService.self) {
            storeKitService.clearPremiumState()
        }

        // 4. Clear recent searches
        if let searchService = try? serviceLocator.retrieve(SearchService.self) {
            searchService.clearRecentSearches()
        }

        // 4a. Unregister the device from APNs before discarding the local token
        //     below. Wiping the keychain/UserDefaults token alone leaves the
        //     device APNs-registered for the signed-out account; this tells the
        //     OS to drop the registration. `NotificationService` is @MainActor
        //     (as is this method), so no boxing is needed.
        if let notificationService = try? serviceLocator.retrieve(NotificationService.self) {
            await notificationService.unregisterForRemoteNotifications()
            // A pending Morning Briefing local notification is scheduled
            // independent of APNs registration - leaving it pending would
            // fire for whichever account is signed in when it triggers.
            notificationService.cancelMorningBriefingNotification()
        }

        // 5. Clear UserDefaults preferences, reset ThemeManager, and wipe
        //    widget/Share-Extension App Group data.
        clearLocalStores(themeManager: themeManager)

        // 8. Wipe every Keychain item this app uses. `SignOutCleanup` deletes
        //    every `kSecAttrService` entry directly so we don't depend on the
        //    per-key API knowing which keys exist.
        SignOutCleanup.wipeKeychain(services: [
            LiveAppLockService.keychainService,
            APIKeysProvider.keychainService,
            LiveNotificationService.keychainService,
        ])

        // 9. Best-effort: delete the user's private CloudKit record zone so a
        //    reinstall on the same iCloud account doesn't restore prior bookmarks
        //    / reading history. Fire-and-forget; failures only log.
        SignOutCleanup.deletePrivateCloudKitZones(LiveStorageService.cloudKitContainerIdentifier)

        if failures.isEmpty {
            Logger.shared.service("Cleared all local user data", level: .info)
        } else {
            Logger.shared.service(
                "Cleared local user data with failures: \(failures.joined(separator: ", "))",
                level: .warning,
            )
        }
        return failures
    }

    /// Stops active playback and any orphaned Live Activity before wiping
    /// user data. `stop()` also tears down Now Playing; the explicit `end()`
    /// is a safety net for an orphaned activity when the queue is already
    /// idle (or the service isn't registered). ActivityKit dismissal is
    /// OS-mediated and asynchronous, so this is best-effort only.
    private static func stopPlayback(serviceLocator: ServiceLocator) {
        if let playbackService = try? serviceLocator.retrieve(PlaybackQueueService.self) {
            playbackService.stop()
        }
        TTSLiveActivityController.shared.end()
    }

    /// Clears SwiftData-backed user data, the CloudKit-synced interest
    /// profile, and the device-local engagement queue. Returns the
    /// identifiers of the steps that failed.
    private static func clearPersistedUserData(serviceLocator: ServiceLocator) async -> [String] {
        var failures: [String] = []

        // Services aren't `Sendable`; box them across the `await` per the
        // CombineAsyncBridge convention used throughout the app.
        if let storageService = try? serviceLocator.retrieve(StorageService.self) {
            let service = UncheckedSendableBox(value: storageService)
            do {
                try await service.value.clearAllUserData()
            } catch {
                Logger.shared.service("Failed to clear user data on sign-out: \(error)", level: .error)
                failures.append("storage")
            }
        }

        if let profileService = try? serviceLocator.retrieve(InterestProfileService.self) {
            let service = UncheckedSendableBox(value: profileService)
            do {
                try await service.value.resetProfile()
            } catch {
                Logger.shared.service(
                    "Failed to clear interest profile on sign-out: \(error)",
                    level: .warning,
                )
                failures.append("interest_profile")
            }
        }
        if let engagementService = try? serviceLocator.retrieve(EngagementEventsService.self) {
            let service = UncheckedSendableBox(value: engagementService)
            do {
                try await service.value.clearAll()
            } catch {
                Logger.shared.service(
                    "Failed to clear engagement queue on sign-out: \(error)",
                    level: .warning,
                )
                failures.append("engagement")
            }
        }

        return failures
    }

    /// Clears per-user UserDefaults keys, resets ThemeManager, and wipes
    /// widget/Share-Extension App Group data.
    private static func clearLocalStores(themeManager: ThemeManager) {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: UserDefaultsKeys.hasCompletedOnboarding)
        defaults.removeObject(forKey: UserDefaultsKeys.isDarkMode)
        defaults.removeObject(forKey: UserDefaultsKeys.useSystemTheme)
        defaults.removeObject(forKey: UserDefaultsKeys.preferredLanguage)
        defaults.removeObject(forKey: UserDefaultsKeys.notificationsEnabled)
        defaults.removeObject(forKey: UserDefaultsKeys.legacyDeviceToken)
        // Pre-generated Morning Briefing content is personalized (digest +
        // ForYou queue) - leaving it would leak into the next signed-in
        // account on a shared device.
        defaults.removeObject(forKey: LiveBriefingCacheService.storageKey)
        // Smart Briefing's "last served" record is likewise personalized
        // and device-local, not tied to sign-in state on shared devices.
        defaults.removeObject(forKey: LiveSmartBriefingCacheService.storageKey)
        // The Home category filter is a per-user preference; leaving it would
        // apply the previous account's filter on the next cold launch.
        defaults.removeObject(forKey: HomeDomainInteractor.selectedCategoryDefaultsKey)

        themeManager.useSystemTheme = true
        themeManager.isDarkMode = false

        let appGroupDefaults = UserDefaults(suiteName: UserDefaultsKeys.appGroupSuiteName)
        appGroupDefaults?.removeObject(forKey: UserDefaultsKeys.sharedArticles)
        appGroupDefaults?.removeObject(forKey: SharedURLQueue.queueKey)
    }
}
