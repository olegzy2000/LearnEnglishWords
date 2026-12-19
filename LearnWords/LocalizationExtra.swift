import Foundation

/// Ключи экранов настроек, облачной синхронизации, импорта, ошибок и помощи.
enum LocalizationExtra {
    static let table: [String: (en: String, ru: String)] = [
        // Настройки
        "settings.title": ("Settings", "Настройки"),
        "settings.appGroupWarning": ("Shared storage is unavailable: the widget can't read words from the app (the signing blocks both App Group and Keychain sharing). Reinstall the app via Sideloadly with a free Apple ID and refresh the widget in Settings; see Help.", "Общее хранилище недоступно: виджет не увидит слова из приложения (подпись блокирует и App Group, и общий Keychain). Переустановите приложение через Sideloadly с бесплатным Apple ID и обновите виджет в настройках; подробности — в «Помощи»."),
        "settings.storageKeychain": ("Widget data sharing: shared Keychain (free Apple ID mode). The widget sees your words.", "Общий доступ к виджету: общий Keychain (режим бесплатного Apple ID). Виджет видит ваши слова."),
        "settings.storageKeychainFooter": ("Keychain groups: %@", "Группы Keychain: %@"),
        "settings.appearanceHeader": ("Widget appearance", "Оформление виджета"),
        "settings.fontSize": ("Font size", "Размер шрифта"),
        "settings.fontSizeSmall": ("Small", "Маленький"),
        "settings.fontSizeMedium": ("Medium", "Средний"),
        "settings.fontSizeLarge": ("Large", "Крупный"),
        "settings.fontDesign": ("Font", "Шрифт"),
        "settings.fontDesignSystem": ("System", "Стандарт"),
        "settings.fontDesignRounded": ("Rounded", "Округлый"),
        "settings.fontDesignSerif": ("Serif", "С засечками"),
        "settings.fontDesignMonospaced": ("Monospaced", "Моноширинный"),
        "settings.widgetShowTopic": ("Show topic", "Показывать тематику"),
        "settings.widgetShowBorder": ("Border", "Рамка"),
        "settings.widgetShowBackground": ("Background", "Подложка"),
        "settings.appearanceFooter": ("Lock screen widgets are tinted by iOS, so colors stay monochrome, and the widget size is set by the system.", "На экране блокировки iOS тонирует виджеты — цвета монохромные, а размер окна задаёт система."),
        "settings.languageHeader": ("Interface language", "Язык интерфейса"),
        "settings.languageFooter": ("English is used by default. The language is also used for widget messages.", "По умолчанию — английский. Язык также используется в подсказках виджета."),
        "settings.rotationHeader": ("Word rotation", "Ротация слов"),
        "settings.interval": ("Rotation interval", "Интервал смены"),
        "settings.shuffle": ("Shuffle words", "Перемешивать слова"),
        "settings.showTranslation": ("Show translation", "Показывать перевод"),
        "settings.rotationFooter": ("The widget changes the word on schedule. Intervals under 15 minutes may be delayed: iOS decides when to update.", "Виджет сам меняет слово по расписанию. Интервалы меньше 15 минут могут срабатывать с задержкой: момент обновления выбирает iOS."),
        "settings.topicsHeader": ("Topics in widget", "Тематики в виджете"),
        "settings.topicsFooter": ("The widget shows words only from enabled topics.", "Виджет показывает слова только из включённых тематик."),
        "settings.addWordsFirst": ("Add words — your topics will appear here.", "Добавьте слова — здесь появятся тематики."),
        "settings.enableAll": ("Enable all topics", "Включить все тематики"),
        "settings.previewHeader": ("Lock screen preview", "Предпросмотр на экране блокировки"),
        "settings.refreshWidget": ("Refresh widget now", "Обновить виджет сейчас"),
        "settings.refreshFooter": ("If the word on the lock screen hasn't changed, tap this button.", "Если на экране блокировки слово не поменялось — нажмите эту кнопку."),

        // Предпросмотр на экране блокировки
        "preview.noActive": ("No active words", "Нет активных слов"),
        "preview.noActiveHint": ("Add words or enable topics above.", "Добавьте слова или включите тематики выше."),
        "preview.nextIn": ("Next word in %@", "Следующее слово через %@"),

        // Импорт
        "import.title": ("Import", "Импорт"),
        "import.chooseFile": ("Choose file…", "Выбрать файл…"),
        "import.sendTemplate": ("Send CSV template", "Отправить шаблон CSV"),
        "import.reading": ("Reading file…", "Читаю файл…"),
        "import.errorTitle": ("Import error", "Ошибка импорта"),
        "import.doneTitle": ("Done", "Готово"),
        "import.resultHeader": ("Parse result", "Результат разбора"),
        "import.file": ("File", "Файл"),
        "import.wordsToImport": ("Words to import", "Слов к импорту"),
        "import.skippedRows": ("Skipped rows", "Пропущено строк"),
        "import.updateExisting": ("Update existing words", "Обновлять существующие слова"),
        "import.importButton": ("Import %d words", "Импортировать %d слов"),
        "import.previewHeader": ("Preview", "Предпросмотр"),
        "import.more": ("… and %d more", "… и ещё %d"),
        "import.added": ("Added: %d", "Добавлено: %d"),
        "import.updated": ("Updated: %d", "Обновлено: %d"),
        "import.skippedSummary": ("Skipped: %d", "Пропущено: %d"),
        "import.errorRows": ("Rows with errors: %d", "Строк с ошибками: %d"),

        // Экспорт слов
        "export.menu": ("Export words (CSV)", "Экспорт слов (CSV)"),
        "export.share": ("Share all words (CSV)", "Отправить все слова (CSV)"),

        // Ошибки импорта
        "err.unsupported": ("File format is not supported. Use .xlsx, .csv or .tsv.", "Формат файла не поддерживается. Используйте .xlsx, .csv или .tsv."),
        "err.empty": ("The file is empty.", "Файл пустой."),
        "err.headerNotFound": ("Header row not found. The first row must contain column names, e.g.: Topic, Word, Definition, Translation.", "Не найдена строка заголовков. Первая строка должна содержать названия столбцов, например: Тематика, Английское слово, Definition, Перевод."),
        "err.noWords": ("No valid words found. Make sure Word and at least one of Definition or Translation are filled in.", "В файле не найдено ни одного корректного слова. Проверьте, что заполнены «Английское слово» и хотя бы одно из «Definition» или «Перевод»."),

        // Помощь: виджет
        "help.title": ("Help", "Помощь"),
        "help.widgetHeader": ("How to add the widget to the lock screen", "Как добавить виджет на экран блокировки"),
        "help.widgetStep1": ("Add words on the Words tab or import a file on the Import tab.", "Добавьте слова на вкладке «Слова» или импортируйте файл на вкладке «Импорт»."),
        "help.widgetStep2": ("Touch and hold the lock screen, then tap Customize → Lock Screen. (Or: Settings → Wallpaper → Customize.)", "Зажмите палец на экране блокировки и нажмите «Настроить» → «Экран блокировки». (Либо: Настройки → Обои → Настроить.)"),
        "help.widgetStep3": ("Tap the frame under the clock — the widget list opens.", "Нажмите на рамку под часами — откроется список виджетов."),
        "help.widgetStep4": ("Find the LearnWords app in the list and choose it.", "Найдите в списке приложение LearnWords и выберите его."),
        "help.widgetStep5": ("Choose the rectangular widget: topic, word and translation appear under the clock. The inline variant (above the clock) shows word — translation.", "Выберите прямоугольный виджет: под часами появятся тематика, слово и перевод. Строчный вариант (над часами, рядом с датой) показывает «слово — перевод»."),
        "help.widgetStep6": ("Tap Done. Words will change automatically on the timer from Settings.", "Нажмите «Готово». Слова будут меняться автоматически по таймеру из настроек."),

        // Помощь: учёба
        "help.studyHeader": ("How to study", "Как учить слова"),
        "help.study1": ("Study → Flashcards: each card shows the word first, then the definition in simple English, then the Russian translation (if filled in). Tap the card or the button to reveal the next step.", "«Учёба → Карточки»: карточка показывает слово, затем определение на простом английском, затем русский перевод (если он заполнен). Нажмите на карточку или кнопку, чтобы открыть следующий шаг."),
        "help.study2": ("Got it schedules the word on the next interval (10 minutes → 1 day → 3 → 7 → 14 → 30 → 60 days); Again returns the word to the end of the queue.", "«Знаю» ставит слово на следующий интервал (10 минут → 1 день → 3 → 7 → 14 → 30 → 60 дней), «Ещё раз» возвращает слово в конец очереди."),
        "help.study3": ("Study → Test: 10 random words, choose the right answer out of four options; at the end you get the score and the list of mistakes.", "«Учёба → Тест»: 10 случайных слов, выберите правильный ответ из четырёх вариантов; в конце — результат и список ошибок."),
        "help.study4": ("Study → Progress: how many words are new, due and learned, plus your accuracy.", "«Учёба → Прогресс»: сколько слов новых, к повторению и выучено, точность ответов."),
        "help.study5": ("The star ★ marks a word as favorite (star in the list or on the card) — you can review only favorites.", "Звёздочка ★ делает слово избранным (звёздочка в списке или на карточке) — можно повторять только избранное."),
        "help.study6": ("The speaker button on a card pronounces the English word.", "Кнопка со значком динамика на карточке озвучивает английское слово."),

        // Помощь: импорт
        "help.importHeader": ("How to import words from Excel", "Как импортировать слова из Excel"),
        "help.import1": (".xlsx or .csv/.tsv file. The first row contains column headers: Topic, Word, Definition, Translation, Example, ExampleTranslation. Only Word and at least one of Definition or Translation are required. If the workbook has several sheets, the Words sheet or the first one is used.", "Файл .xlsx или .csv/.tsv. Первая строка — заголовки столбцов: Тематика, Английское слово, Definition, Перевод, Пример, Перевод примера. Обязательны «Английское слово» и хотя бы одно из «Definition» или «Перевод». Если в книге несколько листов, берётся лист «Words», иначе первый лист."),
        "help.import2": ("On the Import tab you can send yourself a ready CSV template, open it in Excel or Google Sheets, fill it in and save as .xlsx or .csv. To back up all words, use Export words (CSV) in the … menu on the Words tab.", "На вкладке «Импорт» можно отправить себе готовый шаблон CSV, открыть его в Excel или Google Таблицах, заполнить и сохранить как .xlsx или .csv. Чтобы выгрузить все слова, используйте «Экспорт слов (CSV)» в меню «…» на вкладке «Слова»."),

        // Помощь: проблемы с виджетом
        "help.troubleHeader": ("If words don't change", "Если слова не меняются"),
        "help.trouble1": ("iOS decides when to update the widget: intervals under 15 minutes may be delayed.", "iOS сама решает, когда обновлять виджет: интервалы меньше 15 минут могут срабатывать с задержкой."),
        "help.trouble2": ("Open the app → Settings → Refresh widget now.", "Откройте приложение → «Настройки» → «Обновить виджет сейчас»."),
        "help.trouble3": ("Check that the needed topics are enabled in Settings.", "Проверьте, что нужные тематики включены в настройках."),
        "help.trouble4": ("The warning in Settings means the widget can't read the app's words: the signing blocks both App Group and Keychain sharing. With a free Apple ID the shared Keychain normally works — update Sideloadly and reinstall the app, then tap Refresh widget now in Settings. With a paid Apple Developer Program or Xcode signing App Groups are used instead.", "Предупреждение в настройках означает, что виджет не может прочитать слова приложения: подпись блокирует и App Group, и общий Keychain. С бесплатным Apple ID обычно работает общий Keychain — обновите Sideloadly, переустановите приложение и нажмите «Обновить виджет сейчас» в настройках. С платным Apple Developer Program или подписью через Xcode используется App Group."),

        // Помощь: установка и срок работы
        "help.installHeader": ("Installing without a Mac", "Установка без Mac"),
        "help.install1": ("The build runs in GitHub Actions and is installed with Sideloadly on Windows. See README.md in the repository for the full step-by-step guide.", "Сборка идёт в GitHub Actions, установка — через Sideloadly на Windows. Полная пошаговая инструкция — в файле README.md репозитория."),
        "help.install2": ("After installing, open the app, add words on the Words tab (or import a file on the Import tab) and refresh the widget in Settings.", "После установки откройте приложение, добавьте слова на вкладке «Слова» (или импортируйте файл на вкладке «Импорт») и обновите виджет в настройках."),
        "help.expiryHeader": ("App lifetime on iPhone", "Срок работы приложения на iPhone"),
        "help.expiry": ("With a free Apple ID an app installed via Xcode works on the device for 7 days, then it must be reinstalled. With a paid Apple Developer Program — 1 year.", "С бесплатным Apple ID приложение, установленное через Xcode, работает на устройстве 7 дней, затем его нужно переустановить. С платным Apple Developer Program — 1 год."),
    ]
}
