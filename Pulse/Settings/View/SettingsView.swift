import Combine
import EntropyCore
import SwiftUI

// MARK: - SettingsView

struct SettingsView: View {
    @StateObject private var viewModel: SettingsViewModel
    @StateObject private var paywallViewModel: PaywallViewModel
    @StateObject private var lockManager = AppLockManager.shared

    private let serviceLocator: ServiceLocator

    @State private var isPaywallPresented = false
    @StateObject private var premiumStatusViewModel: PremiumStatusViewModel

    init(serviceLocator: ServiceLocator) {
        self.serviceLocator = serviceLocator
        _viewModel = StateObject(wrappedValue: SettingsViewModel(serviceLocator: serviceLocator))
        _paywallViewModel = StateObject(wrappedValue: PaywallViewModel(serviceLocator: serviceLocator))
        _premiumStatusViewModel = StateObject(wrappedValue: PremiumStatusViewModel(serviceLocator: serviceLocator))
    }

    var body: some View {
        ZStack {
            LinearGradient.subtleBackground
                .ignoresSafeArea()

            List {
                SettingsAccountSection(
                    currentUser: viewModel.viewState.currentUser,
                    isDeletingAccount: viewModel.viewState.isDeletingAccount,
                    onSignOutTapped: { viewModel.handle(event: .onSignOutTapped) },
                    onDeleteAccountTapped: { viewModel.handle(event: .onDeleteAccountTapped) },
                )

                SettingsPremiumSection(
                    isPremium: premiumStatusViewModel.isPremium,
                    onUpgradeTapped: { isPaywallPresented = true },
                )

                personalizationSection
                SettingsSecuritySection(lockManager: lockManager)
                notificationsSection
                morningBriefingSection
                contentLanguageSection
                appearanceSection
                dataSection

                SettingsMutedContentSection(
                    mutedSources: viewModel.viewState.mutedSources,
                    mutedKeywords: viewModel.viewState.mutedKeywords,
                    newMutedSource: Binding(
                        get: { viewModel.viewState.newMutedSource },
                        set: { viewModel.handle(event: .onNewMutedSourceChanged($0)) },
                    ),
                    newMutedKeyword: Binding(
                        get: { viewModel.viewState.newMutedKeyword },
                        set: { viewModel.handle(event: .onNewMutedKeywordChanged($0)) },
                    ),
                    onAddMutedSource: { viewModel.handle(event: .onAddMutedSource) },
                    onRemoveMutedSource: { viewModel.handle(event: .onRemoveMutedSource($0)) },
                    onAddMutedKeyword: { viewModel.handle(event: .onAddMutedKeyword) },
                    onRemoveMutedKeyword: { viewModel.handle(event: .onRemoveMutedKeyword($0)) },
                )

                legalSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(Constants.title)
        .alert(Constants.signOut, isPresented: Binding(
            get: { viewModel.viewState.showSignOutConfirmation },
            set: { _ in viewModel.handle(event: .onCancelSignOut) },
        )) {
            Button(Constants.cancel, role: .cancel) {
                HapticManager.shared.tap()
                viewModel.handle(event: .onCancelSignOut)
            }
            Button(Constants.signOut, role: .destructive) {
                HapticManager.shared.notification(.warning)
                viewModel.handle(event: .onConfirmSignOut)
            }
        } message: {
            Text(Constants.signOutConfirm)
        }
        .alert(Constants.deleteAccountTitle, isPresented: Binding(
            get: { viewModel.viewState.showDeleteAccountConfirmation },
            set: { _ in viewModel.handle(event: .onCancelDeleteAccount) },
        )) {
            Button(Constants.cancel, role: .cancel) {
                HapticManager.shared.tap()
                viewModel.handle(event: .onCancelDeleteAccount)
            }
            Button(Constants.deleteAccountConfirm, role: .destructive) {
                HapticManager.shared.notification(.warning)
                viewModel.handle(event: .onConfirmDeleteAccount)
            }
        } message: {
            Text(Constants.deleteAccountMessage)
        }
        .alert(
            AppLocalization.localized("common.error"),
            isPresented: Binding(
                get: { viewModel.viewState.errorMessage != nil },
                set: {
                    if !$0 {
                        viewModel.handle(event: .onDismissError)
                    }
                },
            ),
        ) {
            Button(AppLocalization.localized("common.ok"), role: .cancel) {
                viewModel.handle(event: .onDismissError)
            }
        } message: {
            Text(viewModel.viewState.errorMessage ?? "")
        }
        .alert(
            AppLocalization.localized("settings.notifications_denied.title"),
            isPresented: Binding(
                get: { viewModel.viewState.showNotificationsDeniedAlert },
                set: {
                    if !$0 {
                        viewModel.handle(event: .onDismissNotificationsDeniedAlert)
                    }
                },
            ),
        ) {
            Button(AppLocalization.localized("common.cancel"), role: .cancel) {
                viewModel.handle(event: .onDismissNotificationsDeniedAlert)
            }
            Button(AppLocalization.localized("settings.notifications_denied.open_settings")) {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                viewModel.handle(event: .onDismissNotificationsDeniedAlert)
            }
        } message: {
            Text(AppLocalization.localized("settings.notifications_denied.message"))
        }
        .onAppear {
            viewModel.handle(event: .onAppear)
        }
        .task {
            await premiumStatusViewModel.refresh()
        }
        .sheet(
            isPresented: $isPaywallPresented,
            onDismiss: {
                Task { await premiumStatusViewModel.refresh() }
            },
            content: { PaywallView(viewModel: paywallViewModel) },
        )
    }

    /// Personalization row routes to `Page.forYouSettings`.
    private var personalizationSection: some View {
        Section(Constants.personalizationHeader) {
            NavigationLink(value: Page.forYouSettings) {
                Label {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(Constants.personalizationRowTitle)
                        Text(Constants.personalizationRowSubtitle)
                            .font(Typography.captionMedium).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "sparkles").foregroundStyle(Color.Accent.primary) }
            }
        }
    }

    private var notificationsSection: some View {
        Section(Constants.notifications) {
            Toggle(
                Constants.enableNotifications,
                isOn: Binding(
                    get: { viewModel.viewState.notificationsEnabled },
                    set: { viewModel.handle(event: .onToggleNotifications($0)) },
                ),
            )

            Toggle(Constants.breakingNewsAlerts, isOn: Binding(
                // Preserves child preference when parent toggle is disabled.
                get: { viewModel.viewState.notificationsEnabled && viewModel.viewState.breakingNewsEnabled },
                set: { viewModel.handle(event: .onToggleBreakingNews($0)) },
            ))
            .disabled(!viewModel.viewState.notificationsEnabled)
        }
    }

    private var morningBriefingSection: some View {
        Section(Constants.morningBriefing) {
            Toggle(
                Constants.morningBriefingEnable,
                isOn: Binding(
                    get: { viewModel.viewState.morningBriefingEnabled },
                    set: { newValue in
                        if newValue, !premiumStatusViewModel.isPremium {
                            isPaywallPresented = true
                            return
                        }
                        viewModel.handle(event: .onToggleMorningBriefing(newValue))
                    },
                ),
            )

            if viewModel.viewState.morningBriefingEnabled {
                DatePicker(
                    Constants.morningBriefingTime,
                    selection: Binding(
                        get: { viewModel.viewState.morningBriefingTime },
                        set: { viewModel.handle(event: .onMorningBriefingTimeChanged($0)) },
                    ),
                    displayedComponents: .hourAndMinute,
                )

                Stepper(
                    Constants.morningBriefingArticleCountValue(viewModel.viewState.morningBriefingArticleCount),
                    value: Binding(
                        get: { viewModel.viewState.morningBriefingArticleCount },
                        set: { viewModel.handle(event: .onMorningBriefingArticleCountChanged($0)) },
                    ),
                    in: 3 ... 15,
                )
                .accessibilityLabel(Constants.morningBriefingArticleCount)
                .accessibilityValue("\(viewModel.viewState.morningBriefingArticleCount)")
            }
        }
    }

    private var contentLanguageSection: some View {
        Section(Constants.contentLanguage) {
            Picker(
                Constants.contentLanguageLabel,
                selection: Binding(
                    get: { viewModel.viewState.selectedLanguage },
                    set: { viewModel.handle(event: .onLanguageChanged($0)) },
                ),
            ) {
                ForEach(ContentLanguage.allCases, id: \.self) { language in
                    Text("\(language.flag) \(language.displayName)")
                        .tag(language.rawValue)
                }
            }
        }
    }

    private var appearanceSection: some View {
        Section(Constants.appearance) {
            Toggle(Constants.useSystemTheme, isOn: Binding(
                get: { viewModel.viewState.useSystemTheme },
                set: { viewModel.handle(event: .onToggleSystemTheme($0)) },
            ))

            if !viewModel.viewState.useSystemTheme {
                Toggle(Constants.darkMode, isOn: Binding(
                    get: { viewModel.viewState.isDarkMode },
                    set: { viewModel.handle(event: .onToggleDarkMode($0)) },
                ))
            }
        }
    }

    private var dataSection: some View {
        Section(Constants.data) {
            NavigationLink(value: Page.readingHistory) {
                Label(
                    Constants.readingHistory,
                    systemImage: "clock.arrow.circlepath",
                )
            }
        }
    }

    private var aboutSection: some View {
        Section(Constants.about) {
            HStack {
                Text(Constants.version)
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0")
                    .foregroundStyle(.secondary)
            }

            if let githubURL = URL(string: "https://github.com/BrunoCerberus/Pulse") {
                Link(destination: githubURL) {
                    Label(Constants.viewGithub, systemImage: "link")
                }
            }
        }
    }

    private var legalSection: some View {
        Section(Constants.legal) {
            Link(destination: LegalURLs.privacyPolicy) {
                Label(Constants.privacyPolicy, systemImage: "hand.raised.fill")
            }
            Link(destination: LegalURLs.termsOfService) {
                Label(Constants.termsOfService, systemImage: "doc.text.fill")
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView(serviceLocator: .preview)
    }
    .preferredColorScheme(.dark)
}

@MainActor
enum SettingsCoordinator {
    @MainActor static func start(serviceLocator: ServiceLocator) -> some View {
        SettingsView(serviceLocator: serviceLocator)
    }
}
