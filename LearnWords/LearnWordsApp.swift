import SwiftUI
import UIKit

@main
struct LearnWordsApp: App {
    @StateObject private var library = LibraryViewModel()

    init() {
        Self.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .preferredColorScheme(.dark)
                .onOpenURL { _ in
                    // Переход из виджета: просто открываем приложение.
                }
        }
    }

    /// Глобальные UIKit-элементы в цветах темы: навигация, tab bar, сегменты.
    private static func configureAppearance() {
        let background = UIColor(hex: 0x0B3126)
        let deep = UIColor(hex: 0x07231B)
        let accent = UIColor(hex: 0x2E9E6B)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.backgroundColor = background
        navigation.shadowColor = .clear
        navigation.titleTextAttributes = [.foregroundColor: UIColor.white]
        navigation.largeTitleTextAttributes = [.foregroundColor: UIColor.white]
        let navigationBar = UINavigationBar.appearance()
        navigationBar.standardAppearance = navigation
        navigationBar.scrollEdgeAppearance = navigation
        navigationBar.compactAppearance = navigation

        let tabBar = UITabBarAppearance()
        tabBar.configureWithOpaqueBackground()
        tabBar.backgroundColor = deep
        tabBar.shadowColor = .clear
        let normalColor = UIColor.white.withAlphaComponent(0.6)
        for item in [tabBar.stackedLayoutAppearance, tabBar.inlineLayoutAppearance, tabBar.compactInlineLayoutAppearance] {
            item.normal.iconColor = normalColor
            item.normal.titleTextAttributes = [.foregroundColor: normalColor]
            item.selected.iconColor = .white
            item.selected.titleTextAttributes = [.foregroundColor: UIColor.white]
        }
        let tabBarProxy = UITabBar.appearance()
        tabBarProxy.standardAppearance = tabBar
        tabBarProxy.scrollEdgeAppearance = tabBar

        let segmented = UISegmentedControl.appearance()
        segmented.selectedSegmentTintColor = accent
        // Дорожка сегментов чуть светлее карточки-строки, чтобы контрол читался.
        segmented.backgroundColor = UIColor(hex: 0x18493A)
        segmented.setTitleTextAttributes([.foregroundColor: UIColor.white.withAlphaComponent(0.8)], for: .normal)
        segmented.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
    }
}
