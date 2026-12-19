import Combine
import SwiftUI

/// Manages app theme preferences (dark mode, light mode, system default).
///
/// This singleton observes and persists theme settings to UserDefaults,
/// publishing changes for SwiftUI views to observe.
///
/// ## Usage
/// Apply the theme at the app root:
/// ```swift
/// ContentView()
///     .preferredColorScheme(ThemeManager.shared.colorScheme)
/// ```
///
/// ## Persistence
/// - `isDarkMode`: Whether dark mode is enabled (when not using system theme)
/// - `useSystemTheme`: Whether to follow the system appearance setting
///
/// On first launch, defaults to system theme.
@MainActor
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var isDarkMode: Bool {
        didSet {
            UserDefaults.standard.set(isDarkMode, forKey: UserDefaultsKeys.isDarkMode)
        }
    }

    @Published var useSystemTheme: Bool {
        didSet {
            UserDefaults.standard.set(useSystemTheme, forKey: UserDefaultsKeys.useSystemTheme)
        }
    }

    var colorScheme: ColorScheme? {
        useSystemTheme ? nil : (isDarkMode ? .dark : .light)
    }

    private init() {
        useSystemTheme = UserDefaults.standard.bool(forKey: UserDefaultsKeys.useSystemTheme)
        isDarkMode = UserDefaults.standard.bool(forKey: UserDefaultsKeys.isDarkMode)

        if !UserDefaults.standard.bool(forKey: UserDefaultsKeys.hasLaunched) {
            UserDefaults.standard.set(true, forKey: UserDefaultsKeys.hasLaunched)
            UserDefaults.standard.set(true, forKey: UserDefaultsKeys.useSystemTheme)
            useSystemTheme = true
        }
    }

    func toggleDarkMode() {
        isDarkMode.toggle()
    }

    func setUseSystemTheme(_ value: Bool) {
        useSystemTheme = value
    }
}
