import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            WordsView()
                .tabItem { Label("Слова", systemImage: "book.closed") }
            ImportView()
                .tabItem { Label("Импорт", systemImage: "square.and.arrow.down") }
            SettingsView()
                .tabItem { Label("Настройки", systemImage: "slider.horizontal.3") }
            HelpView()
                .tabItem { Label("Помощь", systemImage: "questionmark.circle") }
        }
    }
}
