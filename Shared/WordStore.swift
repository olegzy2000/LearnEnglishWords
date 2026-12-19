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

    // MARK: - Снимок для виджета (App Group или облако)

    /// URL файла облачной синхронизации (если задан в AppConfig).
    var cloudSyncURL: URL? {
        let raw = AppConfig.cloudSyncURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }
        return URL(string: raw)
    }

    private var snapshotCacheURL: URL {
        containerURL.appendingPathComponent("snapshot_cache.json")
    }

    /// Единая точка входа для виджета:
    /// 1) App Group (если доступен и есть слова);
    /// 2) облако (GitHub raw) — запасной канал без App Group;
    /// 3) локальный кэш последнего скачанного снимка.
    func loadWidgetSnapshot() -> SyncSnapshot {
        if isUsingAppGroup {
            let words = loadWords()
            if !words.isEmpty {
                return SyncSnapshot(words: words, settings: loadSettings())
            }
        }
        if let url = cloudSyncURL, let downloaded = WordStore.fetchSnapshot(from: url) {
            saveCachedSnapshot(downloaded)
            return downloaded
        }
        if let cached = loadCachedSnapshot() {
            return cached
        }
        return SyncSnapshot(words: loadWords(), settings: loadSettings())
    }

    private func saveCachedSnapshot(_ snapshot: SyncSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? fileManager.createDirectory(at: containerURL, withIntermediateDirectories: true)
        try? data.write(to: snapshotCacheURL, options: .atomic)
    }

    private func loadCachedSnapshot() -> SyncSnapshot? {
        guard let data = try? Data(contentsOf: snapshotCacheURL) else { return nil }
        return try? JSONDecoder().decode(SyncSnapshot.self, from: data)
    }

    /// Превращает raw-ссылку GitHub в API-ссылку (нужно для приватного репозитория).
    static func apiURL(fromRawURL url: URL) -> URL? {
        guard url.host == "raw.githubusercontent.com" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        guard parts.count >= 4 else { return nil }
        let user = parts[0]
        let repo = parts[1]
        let branch = parts[2]
        let filePath = parts[3...].joined(separator: "/")
        return URL(string: "https://api.github.com/repos/\(user)/\(repo)/contents/\(filePath)?ref=\(branch)")
    }

    /// Скачивание снимка: raw-ссылка для публичного репозитория либо API GitHub
    /// с токеном (AppConfig.cloudSyncTokenString) для приватного.
    /// К запросу добавляется параметр против кэша CDN GitHub (5 минут).
    static func fetchSnapshot(from url: URL) -> SyncSnapshot? {
        let token = AppConfig.cloudSyncTokenString.trimmingCharacters(in: .whitespacesAndNewlines)
        var targetURL = url
        if !token.isEmpty, let apiURL = apiURL(fromRawURL: url) {
            targetURL = apiURL
        }
        let stamp = Int(Date().timeIntervalSince1970 / 60)
        let separator = targetURL.query == nil ? "?" : "&"
        targetURL = URL(string: targetURL.absoluteString + separator + "v=\(stamp)") ?? targetURL
        return downloadSnapshot(from: targetURL, token: token.isEmpty ? nil : token)
    }

    /// Синхронное скачивание снимка (виджет не поддерживает async в TimelineProvider).
    /// Ограничено таймаутом: при недоступности сети возвращает nil, и используется кэш.
    static func downloadSnapshot(from url: URL, token: String?, timeout: TimeInterval = 6) -> SyncSnapshot? {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = timeout
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/vnd.github.raw", forHTTPHeaderField: "Accept")
            request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        }
        let box = SnapshotBox()
        let semaphore = DispatchSemaphore(value: 0)
        let task = URLSession.shared.dataTask(with: request) { data, _, _ in
            if let data, let snapshot = try? JSONDecoder().decode(SyncSnapshot.self, from: data) {
                box.snapshot = snapshot
            }
            semaphore.signal()
        }
        task.resume()
        _ = semaphore.wait(timeout: .now() + timeout + 2)
        return box.snapshot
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

/// Контейнер для результата фонового скачивания (потокобезопасность).
private final class SnapshotBox: @unchecked Sendable {
    var snapshot: SyncSnapshot?
}
