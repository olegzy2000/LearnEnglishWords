import Foundation

/// Язык интерфейса приложения.
enum AppLanguage: String {
    case en
    case ru
}

/// Локализация интерфейса: английский (по умолчанию) и русский.
/// Язык хранится в настройках приложения (AppSettings.language), чтобы его видел и виджет.
enum L10n {
    /// Текущий язык интерфейса. Обновляется при смене языка в настройках.
    static var language: AppLanguage = AppLanguage(rawValue: WordStore.shared.loadSettings().language) ?? .en

    static var isRussian: Bool { language == .ru }

    /// Тематика по умолчанию для новых слов.
    static var defaultTopic: String { isRussian ? "Общая" : "General" }

    /// Строка по ключу; если ключ не найден — возвращается сам ключ.
    static func t(_ key: String) -> String {
        guard let value = table[key] else { return key }
        return isRussian ? value.ru : value.en
    }

    /// Строка формата: L10n.f("card.left", 5) → "Left: 5".
    static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }

    /// Подпись интервала смены слов в минутах.
    static func intervalTitle(_ minutes: Int) -> String {
        t("interval.\(minutes)")
    }

    static let table: [String: (en: String, ru: String)] =
        LocalizationCore.table.merging(LocalizationExtra.table) { current, _ in current }
}

/// Ключи основных экранов: вкладки, слова, учёба, карточки, тест, прогресс, редактор.
enum LocalizationCore {
    static let table: [String: (en: String, ru: String)] = [
        // Вкладки
        "tab.words": ("Words", "Слова"),
        "tab.study": ("Study", "Учёба"),
        "tab.import": ("Import", "Импорт"),
        "tab.settings": ("Settings", "Настройки"),
        "tab.help": ("Help", "Помощь"),

        // Общее
        "common.cancel": ("Cancel", "Отмена"),
        "common.save": ("Save", "Сохранить"),
        "common.ok": ("OK", "OK"),
        "common.deleteAll": ("Delete all", "Удалить все"),

        // Статусы слов
        "status.new": ("New", "Новое"),
        "status.due": ("To review", "К повторению"),
        "status.reviewing": ("Reviewing", "Повторение"),
        "status.learned": ("Learned", "Выучено"),

        // Вкладка «Слова»
        "words.title": ("Words", "Слова"),
        "words.searchPrompt": ("Search word, definition or translation", "Поиск слова, определения или перевода"),
        "words.emptyTitle": ("No words yet", "Слов пока нет"),
        "words.emptySubtitle": ("Tap + to add a word manually, or import a list on the Import tab.", "Нажмите «+», чтобы добавить слово вручную, или импортируйте список на вкладке «Импорт»."),
        "words.favEmptyTitle": ("No favorite words", "Нет избранных слов"),
        "words.favEmptySubtitle": ("Swipe a word to the right and tap Add to favorites, or tap the star on a card.", "Свайпните слово вправо в списке и нажмите «В избранное» или отметьте звёздочкой на карточке."),
        "words.favOnly": ("Favorites only", "Только избранные"),
        "words.deleteAllMenu": ("Delete all words", "Удалить все слова"),
        "words.addWord": ("Add word", "Добавить слово"),
        "words.deleteAllTitle": ("Delete all words?", "Удалить все слова?"),
        "words.deleteAllMessage": ("This action cannot be undone.", "Это действие нельзя отменить."),
        "words.addToFav": ("Add to favorites", "В избранное"),
        "words.removeFromFav": ("Remove from favorites", "Убрать из избранного"),
        "words.summaryTotal": ("Words", "Слов"),
        "words.summaryReview": ("To review", "К повторению"),
        "words.summaryLearned": ("Learned", "Выучено"),

        // Учёба
        "study.title": ("Study", "Учёба"),
        "study.modeFlashcards": ("Flashcards", "Карточки"),
        "study.modeQuiz": ("Test", "Тест"),
        "study.modeProgress": ("Progress", "Прогресс"),
        "study.noWordsTitle": ("No words yet", "Слов пока нет"),
        "study.noWordsSubtitle": ("Add words on the Words tab or import a file, then come back to study.", "Добавьте слова на вкладке «Слова» или импортируйте файл — и возвращайтесь повторять."),
        "study.favorites": ("★ Favorites", "★ Избранное"),
        "study.sessionDoneTitle": ("Session complete", "Сессия завершена"),
        "study.sessionDoneDetails": ("Correct: %d\nAgain: %d", "Верных ответов: %d\n«Ещё раз»: %d"),
        "study.restart": ("Start over", "Начать заново"),
        "study.nothingDueTitle": ("All done for today", "На сегодня всё"),
        "study.nothingDueSubtitle": ("No words are due. You can review all words from the selected topics.", "Нет слов к повторению. Можно повторить все слова из выбранных тематик."),
        "study.reviewAll": ("Review all words", "Повторить все слова"),

        // Карточка слова
        "card.left": ("Left: %d", "Осталось: %d"),
        "card.knownAgain": ("Got it: %d · Again: %d", "Знаю: %d · Ещё раз: %d"),
        "card.definitionLabel": ("DEFINITION", "ОПРЕДЕЛЕНИЕ"),
        "card.translationLabel": ("TRANSLATION", "ПЕРЕВОД"),
        "card.tapHint": ("Tap the card to reveal more", "Нажмите на карточку, чтобы открыть дальше"),
        "card.showDefinition": ("Show definition", "Показать определение"),
        "card.showTranslation": ("Show translation", "Показать перевод"),
        "card.again": ("Again", "Ещё раз"),
        "card.know": ("Got it", "Знаю"),

        // Тест
        "quiz.minWordsTitle": ("At least 2 words needed", "Нужно минимум 2 слова"),
        "quiz.minWordsSubtitle": ("Add or import words to take the test.", "Добавьте или импортируйте слова, чтобы пройти тест."),
        "quiz.startTitle": ("Word test", "Тест по словам"),
        "quiz.startSubtitle": ("10 questions with answer options. Words are picked randomly from all topics.", "10 вопросов с вариантами ответа. Слова выбираются случайно из всех тематик."),
        "quiz.start": ("Start test", "Начать тест"),
        "quiz.questionOf": ("Question %d of %d", "Вопрос %d из %d"),
        "quiz.correctCount": ("Correct: %d", "Верно: %d"),
        "quiz.chooseTranslation": ("Choose the translation", "Выберите перевод"),
        "quiz.chooseMeaning": ("Choose the meaning", "Выберите значение"),
        "quiz.next": ("Next", "Далее"),
        "quiz.showResult": ("Show result", "Показать результат"),
        "quiz.resultOf": ("%d of %d", "%d из %d"),
        "quiz.accuracy": ("Accuracy: %d%%", "Точность: %d%%"),
        "quiz.wrongWords": ("Words with mistakes", "Слова с ошибками"),
        "quiz.tryAgain": ("Try again", "Пройти ещё раз"),

        // Прогресс
        "progress.total": ("Total words", "Всего слов"),
        "progress.new": ("New", "Новых"),
        "progress.due": ("To review", "К повторению"),
        "progress.learned": ("Learned", "Выучено"),
        "progress.accuracy": ("Accuracy", "Точность"),
        "progress.favorites": ("Favorites", "В избранном"),
        "progress.path": ("Study progress", "Ход изучения"),
        "progress.pathDetails": ("Learned %d of %d words. Correct answers: %d, mistakes: %d.", "Выучено %d из %d слов. Верных ответов: %d, ошибок: %d."),

        // Редактор слова
        "editor.titleNew": ("New word", "Новое слово"),
        "editor.titleEdit": ("Edit word", "Редактирование"),
        "editor.topicHeader": ("Topic", "Тематика"),
        "editor.topicPlaceholder": ("e.g. Food, Travel", "Например: Еда, Путешествия"),
        "editor.topicFooter": ("If the topic is empty, the word goes to \"%@\".", "Если тематика не указана, слово попадёт в «%@»."),
        "editor.wordHeader": ("Word", "Слово"),
        "editor.englishPlaceholder": ("English word or phrase", "Английское слово или фраза"),
        "editor.definitionPlaceholder": ("Definition in simple English", "Определение простыми английскими словами"),
        "editor.translationPlaceholder": ("Translation (optional)", "Перевод (необязательно)"),
        "editor.wordFooter": ("Card order: word → definition → translation. Fill in the word and at least one of: definition or translation.", "Порядок на карточке: слово → определение → перевод. Заполните слово и хотя бы одно из: определение или перевод."),
        "editor.exampleHeader": ("Example (optional)", "Пример (необязательно)"),
        "editor.examplePlaceholder": ("Example sentence", "Предложение с примером"),
        "editor.exampleTranslationPlaceholder": ("Translation of the example", "Перевод примера"),
        "editor.autofillHeader": ("Autofill", "Автозаполнение"),
        "editor.autofillFooter": ("Translation from Google Translate, definitions from dictionaryapi.dev. Tap a suggestion to insert it into an empty field.", "Перевод — из Google Translate, определения — из dictionaryapi.dev. Нажмите на вариант, чтобы подставить его в пустое поле."),
        "editor.fieldDefinition": ("Definition", "Определение"),
        "editor.fieldTranslation": ("Translation", "Перевод"),
        "editor.fieldExample": ("Example", "Пример"),
        "editor.fieldExampleTranslation": ("Example translation", "Перевод примера"),
        "editor.duplicateTitle": ("Word already exists", "Такое слово уже есть"),
        "editor.duplicateMessage": ("This word is already in the list — topic: %@ · %@", "Такое слово уже есть в списке — тематика: %@ · %@"),
        "editor.duplicateHint": ("Already in the list (topic: %@)", "Уже есть в списке (тематика: %@)"),
        "editor.duplicateEmptyValue": ("no definition", "нет определения"),

        // Интервалы смены слов
        "interval.1": ("Every minute", "Каждую минуту"),
        "interval.5": ("Every 5 minutes", "Каждые 5 минут"),
        "interval.15": ("Every 15 minutes", "Каждые 15 минут"),
        "interval.30": ("Every 30 minutes", "Каждые 30 минут"),
        "interval.60": ("Every hour", "Каждый час"),
        "interval.180": ("Every 3 hours", "Каждые 3 часа"),
    ]
}
