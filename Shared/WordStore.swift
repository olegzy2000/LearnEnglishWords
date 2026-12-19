import Foundation

/// Хранилище слов и настроек в общем контейнере App Group.
/// Если App Group недоступен (например, не включён в entitlements),
/// данные сохраняются в Documents приложения — приложение продолжит работать,
/// но виджет не сможет их прочитать (об этом показывается предупреждение).
final class WordStore {
    static let shared = WordStore()

    private let fileManager = FileManager.default

    private init() {}

    // MARK: - Расположение данных

    var isUsingAppGroup: Bool {
        fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupID) != nil
    }

    var containerURL: URL {
        if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupID) {
            return url
        }
        return fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var wordsFileURL: URL {
        containerURL.appendingPathComponent(AppConfig.wordsFileName)
    }

    private var defaults: UserDefaults {
        UserDefaults(suiteName: AppConfig.suiteName) ?? .standard
    }

    // MARK: - Слова

    func loadWords() -> [Word] {
        guard let data = try? Data(contentsOf: wordsFileURL) else { return [] }
        return (try? JSONDecoder().decode([Word].self, from: data)) ?? []
    }

    func saveWords(_ words: [Word]) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(words) else { return }
        try? fileManager.createDirectory(at: containerURL, withIntermediateDirectories: true)
        try? data.write(to: wordsFileURL, options: .atomic)
    }

    /// Слова, активные при текущих настройках (с учётом включённых тематик),
    /// в стабильном порядке — чтобы нумерация слотов не «прыгала».
    func activeWords(settings: AppSettings) -> [Word] {
        WordStore.filterAndSort(loadWords(), settings: settings)
    }

    /// Фильтрация по включённым тематикам и стабильная сортировка.
    static func filterAndSort(_ words: [Word], settings: AppSettings) -> [Word] {
        let filtered: [Word]
        if let enabled = settings.enabledTopics {
            filtered = words.filter { enabled.contains($0.topic) }
        } else {
            filtered = words
        }
        return filtered.sorted { lhs, rhs in
            let byTopic = lhs.topic.localizedCaseInsensitiveCompare(rhs.topic)
            if byTopic != .orderedSame { return byTopic == .orderedAscending }
            let byEnglish = lhs.english.localizedCaseInsensitiveCompare(rhs.english)
            if byEnglish != .orderedSame { return byEnglish == .orderedAscending }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    // MARK: - Настройки

    func loadSettings() -> AppSettings {
        guard let data = defaults.data(forKey: AppConfig.settingsKey),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    func saveSettings(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: AppConfig.settingsKey)
    }

    // MARK: - Снимок для виджета (App Group)

    /// Единая точка входа для виджета: слова и настройки из общего контейнера.
    func loadWidgetSnapshot() -> SyncSnapshot {
        SyncSnapshot(words: loadWords(), settings: loadSettings())
    }

    // MARK: - Слияние импортированных строк

    func merge(rows: [ImportedWordRow], updateExisting: Bool) -> ImportResult {
        var words = loadWords()
        let result = WordStore.merge(rows: rows, into: &words, updateExisting: updateExisting)
        if result.added > 0 || result.updated > 0 {
            saveWords(words)
        }
        return result
    }

    static func merge(rows: [ImportedWordRow], into words: inout [Word], updateExisting: Bool) -> ImportResult {
        var added = 0
        var updated = 0
        var skipped = 0

        var indexByKey: [String: Int] = [:]
        for (index, word) in words.enumerated() {
            indexByKey[matchKey(topic: word.topic, english: word.english)] = index
        }

        for row in rows {
            let key = matchKey(topic: row.topic, english: row.english)
            if let existingIndex = indexByKey[key] {
                guard updateExisting else {
                    skipped += 1
                    continue
                }
                var item = words[existingIndex]
                var changed = false
                if !row.definition.isEmpty, item.definition != row.definition {
                    item.definition = row.definition
                    changed = true
                }
                if !row.translation.isEmpty, item.translation != row.translation {
                    item.translation = row.translation
                    changed = true
                }
                if !row.example.isEmpty, item.example != row.example {
                    item.example = row.example
                    changed = true
                }
                if !row.exampleTranslation.isEmpty, item.exampleTranslation != row.exampleTranslation {
                    item.exampleTranslation = row.exampleTranslation
                    changed = true
                }
                if changed {
                    words[existingIndex] = item
                    updated += 1
                } else {
                    skipped += 1
                }
            } else {
                let word = Word(
                    topic: row.topic,
                    english: row.english,
                    definition: row.definition,
                    translation: row.translation,
                    example: row.example,
                    exampleTranslation: row.exampleTranslation
                )
                words.append(word)
                indexByKey[key] = words.count - 1
                added += 1
            }
        }

        return ImportResult(added: added, updated: updated, skipped: skipped)
    }

    /// Ключ для поиска дубликатов: тематика + английское слово без учёта регистра.
    static func matchKey(topic: String, english: String) -> String {
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanEnglish = english.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return cleanTopic + "|" + cleanEnglish
    }
}
