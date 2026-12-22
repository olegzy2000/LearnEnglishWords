import ActivityKit
import Combine
import Foundation

/// Состояние приложения: слова, настройки и карточка на экране блокировки (Live Activity).
/// Методы вызываются из UI (главный поток); модель намеренно без акторной изоляции,
/// чтобы свободно использоваться в замыканиях SwiftUI.
final class LibraryViewModel: ObservableObject {
    @Published var words: [Word] = []
    @Published var settings: AppSettings = AppSettings()
    @Published private(set) var storageMode: StorageMode = .appGroup

    private let store: WordStore
    /// Карточка на экране блокировки (Live Activity).
    let liveActivity = LiveActivityController()

    init(store: WordStore = .shared) {
        self.store = store
        if DemoMode.shouldSeedWords {
            DemoMode.seedIfNeeded(store: store)
        }
        // Обновляем снимок для расширения-виджета при каждом запуске: в режиме общего
        // Keychain это перекрывает устаревшие данные, оставшиеся после переустановки.
        store.refreshWidgetSnapshot()
        self.storageMode = store.storageMode
        self.words = store.loadWords()
        self.settings = store.loadSettings()
        // Одно слово показывается не больше 5 минут: старые настройки (15–180 минут) подрезаем.
        if self.settings.rotationIntervalSeconds > AppConfig.maximumIntervalSeconds {
            self.settings.rotationIntervalSeconds = AppConfig.maximumIntervalSeconds
            store.saveSettings(self.settings)
        }
        if let demoLanguage = DemoMode.languageOverride, let language = AppLanguage(rawValue: demoLanguage) {
            // Демо-режим (скриншоты): язык меняется только в памяти, в настройки не сохраняется.
            self.settings.language = demoLanguage
            L10n.language = language
        } else {
            L10n.language = AppLanguage(rawValue: self.settings.language) ?? .en
        }
        liveActivity.onStopped = { [weak self] state in
            // Пользователь смахнул карточку — выключаем тумблер. Если карточку завершила
            // система (например, через 8 часов), тумблер остаётся включённым: карточка
            // запустится заново при следующем открытии приложения.
            if state == .dismissed {
                self?.updateSettings { $0.liveActivityEnabled = false }
            }
        }
        if !DemoMode.shouldSeedWords {
            syncLiveActivity()
        }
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

    /// Слово с таким же английским текстом (без учёта регистра) — для проверки дублей
    /// перед добавлением. При редактировании само слово исключается по `id`.
    func existingWord(english: String, excluding id: UUID? = nil) -> Word? {
        let key = english.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return nil }
        return words.first { word in
            word.id != id &&
            word.english.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == key
        }
    }

    func addWord(_ word: Word) {
        var newWord = word
        let cleanTopic = newWord.topic.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanTopic.isEmpty {
            newWord.topic = L10n.defaultTopic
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
        updated.topic = cleanTopic.isEmpty ? L10n.defaultTopic : cleanTopic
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
        syncLiveActivity()
        return result
    }

    // MARK: - Настройки

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        var updated = settings
        mutate(&updated)
        settings = updated
        store.saveSettings(updated)
        L10n.language = AppLanguage(rawValue: updated.language) ?? .en
        syncLiveActivity()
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

    // MARK: - Учёба

    /// Оценка карточки: correct == true — «Знаю», false — «Ещё раз».
    /// Виджет не перезагружаем: отображаемые поля слова не изменились.
    func grade(_ wordID: UUID, correct: Bool) {
        guard let index = words.firstIndex(where: { $0.id == wordID }) else { return }
        var word = words[index]
        StudyEngine.applyAnswer(to: &word, correct: correct)
        words[index] = word
        persistWords(syncCard: false)
    }

    func toggleFavorite(_ wordID: UUID) {
        guard let index = words.firstIndex(where: { $0.id == wordID }) else { return }
        words[index].isFavorite.toggle()
        persistWords(syncCard: false)
    }

    /// Пул слов для учёбы: пустое множество тематик = все тематики.
    func studyPool(topics: Set<String>, favoritesOnly: Bool) -> [Word] {
        var pool = words
        if !topics.isEmpty {
            pool = pool.filter { topics.contains($0.topic) }
        }
        if favoritesOnly {
            pool = pool.filter { $0.isFavorite }
        }
        return pool
    }

    func studyStats() -> StudyEngine.StudyStats {
        StudyEngine.stats(for: words)
    }

    // MARK: - Карточка на экране блокировки (Live Activity)

    /// Приводит карточку в соответствие с настройками: включает/выключает её
    /// и обновляет слово, оформление и таймер смены.
    func syncLiveActivity() {
        liveActivity.apply(enabled: settings.liveActivityEnabled)
        if settings.liveActivityEnabled && !liveActivity.isRunning {
            // Запустить не удалось (Live Activities выключены в iOS, нет слов или лимит) —
            // сбрасываем тумблер, чтобы он не висел включённым без карточки.
            var updated = settings
            updated.liveActivityEnabled = false
            settings = updated
            store.saveSettings(updated)
        }
    }

    private func persistWords(syncCard: Bool = true) {
        store.saveWords(words)
        if syncCard {
            syncLiveActivity()
        }
    }
}

/// Демо-режим для скриншотов и симулятора: запуск с аргументами
/// `-demoSeed -demoScreen <words|study|studyDef|studyBack|quiz|progress|import|settings|help> [-demoLang en|ru]`.
enum DemoMode {
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }

    static var shouldSeedWords: Bool { arguments.contains("-demoSeed") }

    static var screen: String {
        if let index = arguments.firstIndex(of: "-demoScreen"), index + 1 < arguments.count {
            return arguments[index + 1]
        }
        return ""
    }

    /// Язык интерфейса для демо-режима: `-demoLang en` или `-demoLang ru`.
    static var languageOverride: String? {
        if let index = arguments.firstIndex(of: "-demoLang"), index + 1 < arguments.count {
            return arguments[index + 1]
        }
        return nil
    }

    static var initialTab: Int {
        switch screen {
        case "study", "studyDef", "studyBack", "quiz", "progress": return 1
        case "import": return 2
        case "settings": return 3
        case "help": return 4
        default: return 0
        }
    }

    static var initialStudyMode: Int {
        switch screen {
        case "quiz": return 1
        case "progress": return 2
        default: return 0
        }
    }

    /// Сколько дополнительных стадий карточки открыто при старте:
    /// 0 — только слово, 1 — + определение, 2 — + перевод.
    static var initialRevealStage: Int {
        switch screen {
        case "studyDef": return 1
        case "studyBack": return 2
        default: return 0
        }
    }

    static var quizAutoStart: Bool { screen == "quiz" }

    /// Наполняет хранилище примерами, если оно пустое.
    static func seedIfNeeded(store: WordStore) {
        guard store.loadWords().isEmpty else { return }
        let now = Date()
        let day: TimeInterval = 24 * 60 * 60
        let hour: TimeInterval = 60 * 60
        let demo: [Word] = [
            Word(topic: "Food", english: "breakfast",
                 definition: "the first meal of the day, eaten in the morning", translation: "завтрак",
                 example: "I have breakfast at 8 am.", exampleTranslation: "Я завтракаю в 8 утра.",
                 reviewLevel: 6, reviewDueDate: now.addingTimeInterval(5 * day), isFavorite: true, correctCount: 8, wrongCount: 1),
            Word(topic: "Food", english: "to order",
                 definition: "to ask for food or a drink in a café or restaurant", translation: "заказывать",
                 example: "We ordered two coffees.", exampleTranslation: "Мы заказали два кофе.",
                 reviewLevel: 2, reviewDueDate: now.addingTimeInterval(-day), correctCount: 3, wrongCount: 2),
            Word(topic: "Food", english: "delicious",
                 definition: "tasting very good", translation: "вкусный",
                 example: "The soup is delicious.", exampleTranslation: "Суп очень вкусный."),
            Word(topic: "Food", english: "receipt",
                 definition: "a piece of paper that shows you paid for something", translation: "чек",
                 example: "Could I have the receipt, please?", exampleTranslation: "Можно чек, пожалуйста?",
                 isFavorite: true),
            Word(topic: "Travel", english: "flight",
                 definition: "a journey in an airplane", translation: "рейс",
                 example: "Our flight is delayed.", exampleTranslation: "Наш рейс задержан.",
                 reviewLevel: 7, reviewDueDate: now.addingTimeInterval(-day), isFavorite: true, correctCount: 10, wrongCount: 0),
            Word(topic: "Travel", english: "luggage",
                 definition: "bags and cases you take with you when you travel", translation: "багаж",
                 example: "Where is the luggage?", exampleTranslation: "Где находится багаж?",
                 reviewLevel: 1, reviewDueDate: now.addingTimeInterval(-2 * hour), correctCount: 2, wrongCount: 1),
            Word(topic: "Travel", english: "delayed",
                 definition: "happening later than planned", translation: "задержанный",
                 example: "The train is delayed by ten minutes.", exampleTranslation: "Поезд задержан на десять минут."),
            Word(topic: "Travel", english: "boarding pass",
                 definition: "a card you show before you get on a plane", translation: "посадочный талон",
                 example: "Show your boarding pass at the gate.", exampleTranslation: "Покажите посадочный талон на выходе.",
                 isFavorite: true),
            Word(topic: "Work", english: "deadline",
                 definition: "the last day or time when work must be finished", translation: "срок сдачи",
                 example: "The deadline is Friday.", exampleTranslation: "Срок сдачи — пятница.",
                 reviewLevel: 3, reviewDueDate: now.addingTimeInterval(-day), correctCount: 5, wrongCount: 2),
            Word(topic: "Work", english: "meeting",
                 definition: "a time when people come together to talk about work", translation: "встреча",
                 example: "The meeting starts at 10.", exampleTranslation: "Встреча начинается в 10.",
                 reviewLevel: 6, reviewDueDate: now.addingTimeInterval(2 * day), correctCount: 7, wrongCount: 0),
            Word(topic: "Work", english: "colleague",
                 definition: "a person you work with", translation: "коллега",
                 example: "My colleague helps me with the report.", exampleTranslation: "Мой коллега помогает мне с отчётом."),
            Word(topic: "Work", english: "to hire",
                 definition: "to give someone a job", translation: "нанимать",
                 example: "The company hired two engineers.", exampleTranslation: "Компания наняла двух инженеров."),
            Word(topic: "General", english: "serendipity",
                 definition: "finding something good by chance, without looking for it", translation: "счастливая случайность",
                 example: "Finding this café was pure serendipity.", exampleTranslation: "Найти это кафе было чистой случайностью.",
                 reviewLevel: 4, reviewDueDate: now.addingTimeInterval(-day), isFavorite: true, correctCount: 4, wrongCount: 3),
            Word(topic: "General", english: "curious",
                 definition: "wanting to know or learn about something", translation: "любопытный",
                 example: "She is curious about everything.", exampleTranslation: "Она любопытна ко всему."),
        ]
        store.saveWords(demo)
    }
}
