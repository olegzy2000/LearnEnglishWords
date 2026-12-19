import SwiftUI
import UIKit

@main
struct LearnWordsApp: App {
    @StateObject private var library = LibraryViewModel()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Self.configureAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .preferredColorScheme(.light)
                .onOpenURL { _ in
                    // Переход из карточки на экране блокировки: просто открываем приложение.
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        // Вернулись в приложение: подтягиваем карточку к текущему слоту таймера.
                        library.syncLiveActivity()
                    }
                }
        }
    }

    /// Глобальные UIKit-элементы в цветах темы: навигация, tab bar, сегменты.
    private static func configureAppearance() {
        let background = UIColor(hex: 0xEFECEA)
        let bar = UIColor(hex: 0xFFFFFF)
        let accent = UIColor(hex: 0x62AB76)
        let ink = UIColor(hex: 0x141414)
        let inkMuted = UIColor(hex: 0x8C8C8C)

        let navigation = UINavigationBarAppearance()
        navigation.configureWithOpaqueBackground()
        navigation.backgroundColor = background
        navigation.shadowColor = .clear
        navigation.titleTextAttributes = [.foregroundColor: ink]
        navigation.largeTitleTextAttributes = [.foregroundColor: ink]
        let navigationBar = UINavigationBar.appearance()
        navigationBar.standardAppearance = navigation
        navigationBar.scrollEdgeAppearance = navigation
        navigationBar.compactAppearance = navigation

        let tabBar = UITabBarAppearance()
        tabBar.configureWithOpaqueBackground()
        tabBar.backgroundColor = bar
        tabBar.shadowColor = UIColor(hex: 0xE4E1DF)
        for item in [tabBar.stackedLayoutAppearance, tabBar.inlineLayoutAppearance, tabBar.compactInlineLayoutAppearance] {
            item.normal.iconColor = inkMuted
            item.normal.titleTextAttributes = [.foregroundColor: inkMuted]
            item.selected.iconColor = ink
            item.selected.titleTextAttributes = [.foregroundColor: ink]
        }
        let tabBarProxy = UITabBar.appearance()
        tabBarProxy.standardAppearance = tabBar
        tabBarProxy.scrollEdgeAppearance = tabBar

        let segmented = UISegmentedControl.appearance()
        segmented.selectedSegmentTintColor = accent
        // Дорожка сегментов на светлой карточке строки.
        segmented.backgroundColor = UIColor(hex: 0xE7E4E2)
        segmented.setTitleTextAttributes([.foregroundColor: ink.withAlphaComponent(0.75)], for: .normal)
        segmented.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .selected)
    }
}
