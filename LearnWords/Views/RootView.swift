import SwiftUI

struct RootView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State private var selectedTab: Int = DemoMode.initialTab

    var body: some View {
        TabView(selection: $selectedTab) {
            WordsView()
                .tabItem { Label(L10n.t("tab.words"), systemImage: "book.closed.fill") }
                .tag(0)
            StudyView()
                .tabItem { Label(L10n.t("tab.study"), systemImage: "graduationcap.fill") }
                .tag(1)
            ImportView()
                .tabItem { Label(L10n.t("tab.import"), systemImage: "square.and.arrow.down") }
                .tag(2)
            SettingsView()
                .tabItem { Label(L10n.t("tab.settings"), systemImage: "slider.horizontal.3") }
                .tag(3)
            HelpView()
                .tabItem { Label(L10n.t("tab.help"), systemImage: "questionmark.circle.fill") }
                .tag(4)
        }
        .tint(Theme.primary)
        .fontDesign(.rounded)
        // При смене языка интерфейса пересобираем вкладки, чтобы все строки обновились сразу.
        .id(library.settings.language)
    }
}
