import Foundation

/// Настройки, которые должны быть доступны и приложению, и виджету.
enum AppConfig {
    /// Идентификатор App Group. Должен совпадать с entitlements обоих таргетов.
    static let appGroupID = "group.com.learnwords.shared"
    static let suiteName = appGroupID
    static let wordsFileName = "words.json"

    // Запасной общий доступ к данным виджета через Keychain (бесплатный Apple ID,
    // когда App Group недоступен). Группы строятся в рантайме из Team ID:
    // `<TEAM>.com.olegzy2000.learnwords.shared` и дефолтная группа виджета
    // `<TEAM>.com.olegzy2000.learnwords.widget`.
    /// Суффикс общей keychain-группы: `<TEAM>.<app>.<sharedKeychainName>`.
    static let sharedKeychainName = "shared"
    /// Суффикс bundle ID виджета (совпадает с PRODUCT_BUNDLE_IDENTIFIER таргета LearnWordsWidget).
    static let widgetBundleIDSuffix = ".widget"
    /// Bundle ID приложения — запасной вариант, если Bundle.main недоступен.
    static let appBundleID = "com.olegzy2000.learnwords"
    /// Service / account keychain-элемента со снимком данных для виджета.
    static let keychainService = "learnwords.widget.snapshot.v1"
    static let keychainAccount = "snapshot"
    static let settingsKey = "learnwords.settings.v1"
    static let deepLinkScheme = "learnwords"
    static let defaultTopic = "Общая"
    static let minimumIntervalSeconds = 60
    /// Максимальный интервал показа одного слова в карточке на экране блокировки — 5 минут.
    static let maximumIntervalSeconds = 300

    /// Интервал смены слов, ограниченный допустимым диапазоном (1–5 минут).
    static func clampedInterval(_ seconds: Int) -> Int {
        min(max(minimumIntervalSeconds, seconds), maximumIntervalSeconds)
    }

    static let intervalOptions: [IntervalOption] = [
        IntervalOption(minutes: 1),
        IntervalOption(minutes: 5),
    ]
}

/// Вариант интервала смены слов для экрана настроек (подпись подставляется по языку интерфейса).
struct IntervalOption: Identifiable, Hashable {
    let minutes: Int

    var id: Int { minutes }
    var seconds: Int { minutes * 60 }
}

/// Одно английское слово (или фраза) с тематикой и прогрессом изучения.
/// Структура карточки: слово → определение на простом английском → перевод на русский (опционально).
struct Word: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var topic: String = AppConfig.defaultTopic
    var english: String = ""
    /// Определение на простом английском (показывается на карточке после слова).
    var definition: String = ""
    /// Русский перевод — необязателен.
    var translation: String = ""
    var example: String = ""
    var exampleTranslation: String = ""
    var createdAt: Date = Date()

    // Интервальное повторение (упрощённый SM-2).
    /// Ступень изучения: 0 — новое слово.
    var reviewLevel: Int = 0
    /// Когда показать слово снова (nil — слово новое).
    var reviewDueDate: Date? = nil
    var isFavorite: Bool = false
    var correctCount: Int = 0
    var wrongCount: Int = 0

    init(
        id: UUID = UUID(),
        topic: String = AppConfig.defaultTopic,
        english: String = "",
        definition: String = "",
        translation: String = "",
        example: String = "",
        exampleTranslation: String = "",
        createdAt: Date = Date(),
        reviewLevel: Int = 0,
        reviewDueDate: Date? = nil,
        isFavorite: Bool = false,
        correctCount: Int = 0,
        wrongCount: Int = 0
    ) {
        self.id = id
        self.topic = topic
        self.english = english
        self.definition = definition
        self.translation = translation
        self.example = example
        self.exampleTranslation = exampleTranslation
        self.createdAt = createdAt
        self.reviewLevel = reviewLevel
        self.reviewDueDate = reviewDueDate
        self.isFavorite = isFavorite
        self.correctCount = correctCount
        self.wrongCount = wrongCount
    }

    /// Русский перевод, а если его нет — английское определение.
    /// Используется в виджете и строке списка.
    var translationOrDefinition: String {
        translation.isEmpty ? definition : translation
    }

    private enum CodingKeys: String, CodingKey {
        case id, topic, english, definition, translation, example, exampleTranslation, createdAt
        case reviewLevel, reviewDueDate, isFavorite, correctCount, wrongCount
    }

    /// Устойчивое декодирование: старые файлы без новых полей читаются нормально.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.topic = try container.decodeIfPresent(String.self, forKey: .topic) ?? AppConfig.defaultTopic
        self.english = try container.decodeIfPresent(String.self, forKey: .english) ?? ""
        self.definition = try container.decodeIfPresent(String.self, forKey: .definition) ?? ""
        self.translation = try container.decodeIfPresent(String.self, forKey: .translation) ?? ""
        self.example = try container.decodeIfPresent(String.self, forKey: .example) ?? ""
        self.exampleTranslation = try container.decodeIfPresent(String.self, forKey: .exampleTranslation) ?? ""
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.reviewLevel = try container.decodeIfPresent(Int.self, forKey: .reviewLevel) ?? 0
        self.reviewDueDate = try container.decodeIfPresent(Date.self, forKey: .reviewDueDate)
        self.isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        self.correctCount = try container.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0
        self.wrongCount = try container.decodeIfPresent(Int.self, forKey: .wrongCount) ?? 0
    }
}

/// Размер шрифта в виджете на экране блокировки.
enum WidgetFontSize: String, Codable, CaseIterable {
    case small, medium, large
}

/// Гарнитура системного шрифта в виджете (свои шрифты в WidgetKit ненадёжны).
enum WidgetFontDesign: String, Codable, CaseIterable {
    case system, rounded, serif, monospaced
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
    /// Язык интерфейса: "en" (по умолчанию) или "ru". Хранится в настройках,
    /// чтобы карточка на экране блокировки тоже знала выбранный язык.
    var language: String = "en"

    /// Карточка на экране блокировки (Live Activity) включена пользователем.
    var liveActivityEnabled: Bool = false

    // Оформление карточки на экране блокировки.
    var widgetFontSize: WidgetFontSize = .medium
    var widgetFontDesign: WidgetFontDesign = .system
    var widgetShowBorder: Bool = false
    var widgetShowBackground: Bool = false

    /// Интервал смены слов с учётом ограничения «одно слово не больше 5 минут».
    var effectiveRotationIntervalSeconds: Int {
        AppConfig.clampedInterval(rotationIntervalSeconds)
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case rotationIntervalSeconds, enabledTopics, shuffle, shuffleSeed, showTranslation, language
        case liveActivityEnabled
        case widgetFontSize, widgetFontDesign, widgetShowBorder, widgetShowBackground
    }

    /// Устойчивое декодирование: старые настройки без новых полей читаются нормально.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rotationIntervalSeconds = try container.decodeIfPresent(Int.self, forKey: .rotationIntervalSeconds) ?? 900
        enabledTopics = try container.decodeIfPresent(Set<String>.self, forKey: .enabledTopics)
        shuffle = try container.decodeIfPresent(Bool.self, forKey: .shuffle) ?? false
        shuffleSeed = try container.decodeIfPresent(Int.self, forKey: .shuffleSeed) ?? 1
        showTranslation = try container.decodeIfPresent(Bool.self, forKey: .showTranslation) ?? true
        language = try container.decodeIfPresent(String.self, forKey: .language) ?? "en"
        liveActivityEnabled = try container.decodeIfPresent(Bool.self, forKey: .liveActivityEnabled) ?? false
        // Неизвестное значение (например, из будущей версии) откатывается к умолчанию.
        widgetFontSize = (try? container.decodeIfPresent(WidgetFontSize.self, forKey: .widgetFontSize)) ?? .medium
        widgetFontDesign = (try? container.decodeIfPresent(WidgetFontDesign.self, forKey: .widgetFontDesign)) ?? .system
        widgetShowBorder = try container.decodeIfPresent(Bool.self, forKey: .widgetShowBorder) ?? false
        widgetShowBackground = try container.decodeIfPresent(Bool.self, forKey: .widgetShowBackground) ?? false
    }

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
    let definition: String
    let translation: String
    let example: String
    let exampleTranslation: String
    /// Номер строки в файле (для сообщений об ошибках).
    let line: Int

    init(topic: String, english: String, definition: String = "", translation: String, example: String, exampleTranslation: String, line: Int) {
        self.id = UUID()
        self.topic = topic
        self.english = english
        self.definition = definition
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
struct SyncSnapshot: Codable {
    var updatedAt: Date = Date()
    var words: [Word] = []
    var settings: AppSettings = AppSettings()
}
