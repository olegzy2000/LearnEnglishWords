import Foundation

/// Хранилище слов и настроек в общем контейнере App Group.
/// Если App Group недоступен (например, бесплатный Apple ID и Sideloadly),
/// данные сохраняются в Documents приложения, а снимок для виджета дублируется
/// в общий Keychain (`KeychainSharedStore`) — виджет продолжит работать.
/// Если недоступны и App Group, и Keychain, приложение работает локально,
/// а в настройках показывается предупреждение.
/// Где хранятся данные и как виджет их получает.
enum StorageMode: Equatable {
    /// Общий контейнер App Group (платный аккаунт, Xcode-подпись).
    case appGroup
    /// Общий Keychain (бесплатный Apple ID, например Sideloadly): App Group недоступен,
    /// но приложение и виджет видят общую keychain-группу.
    case sharedKeychain
    /// Только контейнер приложения: виджет данные не увидит.
    case localOnly
}

final class WordStore {
    static let shared = WordStore()

    private let fileManager = FileManager.default
    private let sharedKeychain = KeychainSharedStore.shared

    private init() {}

    // MARK: - Расположение данных

    var isUsingAppGroup: Bool {
        fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppConfig.appGroupID) != nil
    }

    /// Как приложение делится данными с виджетом в текущей подписи.
    var storageMode: StorageMode {
        if isUsingAppGroup { return .appGroup }
        if sharedKeychain.isAvailable { return .sharedKeychain }
        return .localOnly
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
        mirrorSnapshotToKeychainIfNeeded()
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
        mirrorSnapshotToKeychainIfNeeded()
    }

    // MARK: - Снимок для виджета (App Group или общий Keychain)

    /// Единая точка входа для виджета: слова и настройки из App Group,
    /// а если он недоступен — из общего Keychain (бесплатный Apple ID).
    func loadWidgetSnapshot() -> SyncSnapshot {
        if isUsingAppGroup {
            let snapshot = SyncSnapshot(words: loadWords(), settings: loadSettings())
            if !snapshot.words.isEmpty { return snapshot }
            // App Group доступен, но пуст: возможно, свежие данные лежат в keychain-снимке.
            if let keychainSnapshot = sharedKeychain.load(), !keychainSnapshot.words.isEmpty {
                return keychainSnapshot
            }
            return snapshot
        }
        if let keychainSnapshot = sharedKeychain.load() {
            return keychainSnapshot
        }
        return SyncSnapshot(words: loadWords(), settings: loadSettings())
    }

    /// Принудительно обновляет снимок для виджета. Вызывается при старте приложения:
    /// в режиме общего Keychain перекрывает устаревший снимок, который мог остаться
    /// в Keychain после переустановки (Keychain переживает удаление приложения).
    func refreshWidgetSnapshot() {
        mirrorSnapshotToKeychainIfNeeded()
    }

    /// Когда App Group недоступен, дублируем снимок в общий Keychain — его читает виджет.
    private func mirrorSnapshotToKeychainIfNeeded() {
        guard !isUsingAppGroup else { return }
        let snapshot = SyncSnapshot(words: loadWords(), settings: loadSettings())
        sharedKeychain.save(snapshot)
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
