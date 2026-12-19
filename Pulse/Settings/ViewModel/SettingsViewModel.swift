import Combine
import EntropyCore
import Foundation
import UIKit

/// ViewModel for the Settings screen.
///
/// Maps `SettingsViewEvent`s to `SettingsDomainAction`s via
/// `SettingsEventActionMap`, reduces interactor + theme + auth state into
/// `SettingsViewState` via `SettingsViewStateReducer`, and drives the
/// Firebase sign-out / delete-account flows (whose data wipe lives in
/// `UserDataWiper`).
@MainActor
final class SettingsViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = SettingsViewState
    typealias ViewEvent = SettingsViewEvent

    @Published private(set) var viewState: SettingsViewState = .initial

    private let serviceLocator: ServiceLocator
    private let interactor: SettingsDomainInteractor
    private let themeManager: ThemeManager
    private let authenticationManager: AuthenticationManager
    private let viewControllerProvider: () -> UIViewController?
    private let eventMap = SettingsEventActionMap()
    private let reducer = SettingsViewStateReducer()
    private var authService: AuthService?
    private var analyticsService: AnalyticsService?
    private var cancellables = Set<AnyCancellable>()

    init(
        serviceLocator: ServiceLocator,
        themeManager: ThemeManager? = nil,
        authenticationManager: AuthenticationManager? = nil,
        viewControllerProvider: (() -> UIViewController?)? = nil,
    ) {
        self.serviceLocator = serviceLocator
        interactor = SettingsDomainInteractor(serviceLocator: serviceLocator)
        self.themeManager = themeManager ?? .shared
        self.authenticationManager = authenticationManager ?? .shared
        self.viewControllerProvider = viewControllerProvider ?? Self.defaultViewControllerProvider
        authService = try? serviceLocator.retrieve(AuthService.self)
        analyticsService = try? serviceLocator.retrieve(AnalyticsService.self)
        setupBindings()
    }

    func handle(event: SettingsViewEvent) {
        switch event {
        case let .onToggleDarkMode(enabled):
            themeManager.isDarkMode = enabled
        case let .onToggleSystemTheme(enabled):
            themeManager.useSystemTheme = enabled
        case .onAddMutedSource:
            // Reads the interactor's current draft text, so it can't live in
            // the pure event-to-action map.
            interactor.dispatch(action: .addMutedSource(interactor.currentState.newMutedSource))
        case .onAddMutedKeyword:
            interactor.dispatch(action: .addMutedKeyword(interactor.currentState.newMutedKeyword))
        case .onConfirmSignOut:
            handleSignOut()
        case .onConfirmDeleteAccount:
            handleDeleteAccount()
        default:
            if let action = eventMap.map(event: event) {
                interactor.dispatch(action: action)
            }
        }
    }

    private func handleSignOut() {
        guard let authService else { return }
        authService.signOut()
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    self?.interactor.dispatch(action: .setShowSignOutConfirmation(false))
                    if case let .failure(error) = completion {
                        Logger.shared.service("Sign out failed: \(error.localizedDescription)", level: .error)
                    }
                },
                receiveValue: { [weak self] _ in
                    guard let self else { return }
                    // Capture deps strongly into locals BEFORE spawning the
                    // Task. After Firebase sign-out, AuthenticationManager
                    // flips state and RootView tears down the Coordinator;
                    // SettingsViewModel can be released before the Task body
                    // ever runs. A `[weak self]` Task here would silently
                    // skip the cleanup - exactly the orphan-PII bug this
                    // flow is supposed to prevent.
                    let serviceLocator = serviceLocator
                    let themeManager = themeManager
                    let interactor = interactor
                    Task { @MainActor in
                        let failures = await UserDataWiper.clearAllUserData(
                            serviceLocator: serviceLocator,
                            themeManager: themeManager,
                        )
                        if !failures.isEmpty {
                            UserDataWiper.surfacePartialCleanupFailure(
                                key: "account.sign_out.cleanup_partial_failure",
                                interactor: interactor,
                            )
                        }
                    }
                },
            )
            .store(in: &cancellables)
    }

    private func handleDeleteAccount() {
        guard let authService, let viewController = viewControllerProvider() else { return }
        interactor.dispatch(action: .setShowDeleteAccountConfirmation(false))
        interactor.dispatch(action: .setIsDeletingAccount(true))

        authService.deleteAccount(presenting: viewController)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case let .failure(error) = completion {
                        // Failure path clears the spinner immediately; success
                        // path defers the clear until cleanup finishes so the
                        // user isn't dropped back to Settings mid-wipe.
                        self?.interactor.dispatch(action: .setIsDeletingAccount(false))
                        // Silently swallow user-cancelled re-auth; show everything else.
                        if case AuthError.signInCancelled = error {
                            Logger.shared.service("Account deletion cancelled by user", level: .info)
                        } else {
                            let message = "Account deletion failed: \(error.localizedDescription)"
                            Logger.shared.service(message, level: .error)
                            self?.analyticsService?.recordError(error)
                        }
                    }
                },
                receiveValue: { [weak self] _ in
                    guard let self else { return }
                    analyticsService?.logEvent(.deleteAccount)
                    // Same rationale as `handleSignOut`: capture deps strongly
                    // so cleanup doesn't get cancelled by the auth-state flip
                    // releasing this view model. Worse here than sign-out
                    // because the Firebase account is already gone - leaving
                    // local data orphan would be a direct LGPD / GDPR
                    // right-to-erasure violation.
                    let serviceLocator = serviceLocator
                    let themeManager = themeManager
                    let interactor = interactor
                    Task { @MainActor in
                        let failures = await UserDataWiper.clearAllUserData(
                            serviceLocator: serviceLocator,
                            themeManager: themeManager,
                        )
                        interactor.dispatch(action: .setIsDeletingAccount(false))
                        if !failures.isEmpty {
                            UserDataWiper.surfacePartialCleanupFailure(
                                key: "account.delete.cleanup_partial_failure",
                                interactor: interactor,
                            )
                        }
                    }
                },
            )
            .store(in: &cancellables)
    }

    private static func defaultViewControllerProvider() -> UIViewController? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first(where: \.isKeyWindow)?.rootViewController
    }

    private func setupBindings() {
        // Use CombineLatest4 directly instead of nested combineLatest to reduce overhead
        Publishers.CombineLatest4(
            interactor.statePublisher,
            themeManager.$isDarkMode.removeDuplicates(),
            themeManager.$useSystemTheme.removeDuplicates(),
            authenticationManager.authStatePublisher.removeDuplicates(),
        )
        // Debounce rapid changes to prevent excessive UI updates during theme toggling
        .debounce(for: .milliseconds(16), scheduler: DispatchQueue.main)
        .map { [reducer] state, isDarkMode, useSystemTheme, authState in
            reducer.reduce(domainState: SettingsViewInputs(
                domainState: state,
                isDarkMode: isDarkMode,
                useSystemTheme: useSystemTheme,
                authState: authState,
            ))
        }
        .removeDuplicates()
        .receive(on: DispatchQueue.main)
        .assign(to: &$viewState)
    }
}
