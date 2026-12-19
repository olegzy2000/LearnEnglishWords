import SwiftUI

struct RootView: View {
    @State private var selectedTab: Int = DemoMode.initialTab

    var body: some View {
        TabView(selection: $selectedTab) {
            WordsView()
                .tabItem { Label("Слова", systemImage: "book.closed") }
                .tag(0)
            StudyView()
                .tabItem { Label("Учёба", systemImage: "graduationcap") }
                .tag(1)
            ImportView()
                .tabItem { Label("Импорт", systemImage: "square.and.arrow.down") }
                .tag(2)
            SettingsView()
                .tabItem { Label("Настройки", systemImage: "slider.horizontal.3") }
                .tag(3)
            HelpView()
                .tabItem { Label("Помощь", systemImage: "questionmark.circle") }
                .tag(4)
        }
    }
}
