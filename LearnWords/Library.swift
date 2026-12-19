import Foundation
import WidgetKit

/// Состояние приложения: слова, настройки и синхронизация с виджетом.
/// Методы вызываются из UI (главный поток); модель намеренно без акторной изоляции,
/// чтобы свободно использоваться в замыканиях SwiftUI.
final class LibraryViewModel: ObservableObject {
    @Published var words: [Word] = []
    @Published var settings: AppSettings = AppSettings()
    @Published private(set) var isUsingAppGroup: Bool = true

    private let store: WordStore

    init(store: WordStore = .shared) {
        self.store = store
        self.isUsingAppGroup = store.isUsingAppGroup
        self.words = store.loadWords()
        self.settings = store.loadSettings()
    }

    // MARK: - Производные данные

    /// Все тематики, отсортированные по алфавиту.
    var topics: [String] {
        Array(Set(words.map { $0.topic })).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    /// Слова, которые сейчас попадают в виджет (с учётом включённых тематик).
    var activeWords: [Word] {
        store.activeWords(settings: settings)
    }

    func words(in topic: String) -> [Word] {
        words
            .filter { $0.topic == topic }
            .sorted { $0.english.localizedCaseInsensitiveCompare($1.english) == .orderedAscending }
    }

    func isTopicEnabled(_ topic: String) -> Bool {
        settings.isTopicEnabled(topic)
    }

    // MARK: - Редактирование слов

    func addWord(_ word: Word) {
        var newWord = word
        let cleanTopic = newWord.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanTopic.isEmpty {
            newWord.topic = AppConfig.defaultTopic
        } else {
            newWord.topic = cleanTopic
        }
        words.append(newWord)
        persistWords()
    }

    func updateWord(_ word: Word) {
        guard let index = words.firstIndex(where: { $0.id == word.id }) else { return }
        var updated = word
        let cleanTopic = updated.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.topic = cleanTopic.isEmpty ? AppConfig.defaultTopic : cleanTopic
        words[index] = updated
        persistWords()
    }

    func deleteWords(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        words.removeAll { ids.contains($0.id) }
        persistWords()
    }

    func deleteAllWords() {
        words.removeAll()
        persistWords()
    }

    func importRows(_ rows: [ImportedWordRow], updateExisting: Bool) -> ImportResult {
        let result = store.merge(rows: rows, updateExisting: updateExisting)
        words = store.loadWords()
        reloadWidgets()
        return result
    }

    // MARK: - Настройки

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var updated = settings
        mutate(&updated)
        settings = updated
        store.saveSettings(updated)
        reloadWidgets()
    }

    func setTopicEnabled(_ topic: String, enabled: Bool) {
        let allTopics = Set(topics)
        updateSettings { current in
            var enabledTopics = current.enabledTopics ?? allTopics
            if enabled {
                enabledTopics.insert(topic)
            } else {
                enabledTopics.remove(topic)
            }
            current.enabledTopics = enabledTopics
        }
    }

    func enableAllTopics() {
        updateSettings { $0.enabledTopics = nil }
    }

    func setShuffle(_ on: Bool) {
        updateSettings { current in
            current.shuffle = on
            if on {
                current.shuffleSeed = Int.random(in: 1...1_000_000)
            }
        }
    }

    // MARK: - Виджет

    func reloadWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func persistWords() {
        store.saveWords(words)
        reloadWidgets()
    }
}
