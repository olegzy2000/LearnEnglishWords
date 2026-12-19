import SwiftUI

@main
struct LearnWordsApp: App {
    @StateObject private var library = LibraryViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .onOpenURL { _ in
                    // Переход из виджета: просто открываем приложение.
                }
        }
    }
}
