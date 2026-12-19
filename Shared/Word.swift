import Foundation

/// Настройки, которые должны быть доступны и приложению, и виджету.
enum AppConfig {
    /// Идентификатор App Group. Должен совпадать с entitlements обоих таргетов.
    static let appGroupID = "group.com.learnwords.shared"
    static let suiteName = appGroupID
    static let wordsFileName = "words.json"
    static let settingsKey = "learnwords.settings.v1"
    static let widgetKind = "LockScreenWordWidget"
    static let deepLinkScheme = "learnwords"
    static let defaultTopic = "Общая"
    static let minimumIntervalSeconds = 60

    /// Запасной канал синхронизации «приложение → виджет» без App Group
    /// (нужен для бесплатного Apple ID, когда App Groups недоступна).
    /// Raw-ссылка на файл words_sync.json в вашем репозитории GitHub:
    /// https://raw.githubusercontent.com/<логин>/<репозиторий>/<ветка>/LearnWordsSync/words_sync.json
    /// Пустая строка — облачная синхронизация выключена.
    static let cloudSyncURLString = "https://raw.githubusercontent.com/olegzy2000/LearnEnglishWords/master/LearnWordsSync/words_sync.json"

    /// Токен GitHub (fine-grained, Contents: Read and write) — нужен только если
    /// репозиторий ПРИВАТНЫЙ. При заполненном токене виджет автоматически скачивает
    /// файл через API GitHub. Если репозиторий публичный — оставьте пустым.
    static let cloudSyncTokenString = ""

    static let intervalOptions: [IntervalOption] = [
        IntervalOption(minutes: 1, title: "Каждую минуту"),
        IntervalOption(minutes: 5, title: "Каждые 5 минут"),
        IntervalOption(minutes: 15, title: "Каждые 15 минут"),
        IntervalOption(minutes: 30, title: "Каждые 30 минут"),
        IntervalOption(minutes: 60, title: "Каждый час"),
        IntervalOption(minutes: 180, title: "Каждые 3 часа"),
    ]
}

/// Вариант интервала смены слов для экрана настроек.
struct IntervalOption: Identifiable, Hashable {
    let minutes: Int
    let title: String

    var id: Int { minutes }
    var seconds: Int { minutes * 60 }
}

/// Одно английское слово (или фраза) с переводом и тематикой.
struct Word: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var topic: String = AppConfig.defaultTopic
    var english: String = ""
    var translation: String = ""
    var example: String = ""
    var exampleTranslation: String = ""
    var createdAt: Date = Date()
}

/// Пользовательские настройки ротации слов.
struct AppSettings: Codable, Equatable {
    /// Интервал смены слов в секундах (минимум 60).
    var rotationIntervalSeconds: Int = 900
    /// nil — показывать все тематики; иначе только перечисленные.
    var enabledTopics: Set<String>? = nil
    var shuffle: Bool = false
    var shuffleSeed: Int = 1
    var showTranslation: Bool = true

    func isTopicEnabled(_ topic: String) -> Bool {
        guard let enabledTopics else { return true }
        return enabledTopics.contains(topic)
    }
}

/// Строка из Excel/CSV перед импортом.
struct ImportedWordRow: Identifiable, Hashable, Sendable {
    let id: UUID
    let topic: String
    let english: String
    let translation: String
    let example: String
    let exampleTranslation: String
    /// Номер строки в файле (для сообщений об ошибках).
    let line: Int

    init(topic: String, english: String, translation: String, example: String, exampleTranslation: String, line: Int) {
        self.id = UUID()
        self.topic = topic
        self.english = english
        self.translation = translation
        self.example = example
        self.exampleTranslation = exampleTranslation
        self.line = line
    }
}

struct ImportResult: Equatable, Sendable {
    let added: Int
    let updated: Int
    let skipped: Int
}

struct ParsedImport: Sendable {
    let rows: [ImportedWordRow]
    let skippedLines: [Int]
}

/// Снимок данных для виджета: слова + настройки.
/// Используется как формат файла облачной синхронизации.
struct SyncSnapshot: Codable {
    var updatedAt: Date = Date()
    var words: [Word] = []
    var settings: AppSettings = AppSettings()
}
