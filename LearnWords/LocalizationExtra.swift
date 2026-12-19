import Foundation

/// Ключи экранов настроек, облачной синхронизации, импорта, ошибок и помощи.
enum LocalizationExtra {
    static let table: [String: (en: String, ru: String)] = [
        // Настройки
        "settings.title": ("Settings", "Настройки"),
        "settings.appGroupWarning": ("Shared storage is unavailable: the lock screen card can't read words from the app (the signing blocks both App Group and Keychain sharing). Reinstall the app via Sideloadly with a free Apple ID; see Help.", "Общее хранилище недоступно: карточка на экране блокировки не увидит слова из приложения (подпись блокирует и App Group, и общий Keychain). Переустановите приложение через Sideloadly с бесплатным Apple ID; подробности — в «Помощи»."),
        "settings.storageKeychain": ("Card data sharing: shared Keychain (free Apple ID mode). The lock screen card sees your words.", "Общий доступ к карточке: общий Keychain (режим бесплатного Apple ID). Карточка видит ваши слова."),
        "settings.storageKeychainFooter": ("Keychain groups: %@", "Группы Keychain: %@"),
        "settings.liveActivityHeader": ("Lock screen card", "Карточка на экране блокировки"),
        "settings.liveActivityToggle": ("Show card", "Показывать карточку"),
        "settings.liveActivityFooter": ("A big full-width word card on the Lock Screen. iOS keeps it for up to 8 hours (then it may stay up to 4 more hours). While the card is on, the app runs silently in the background so the word changes every 1–5 minutes — this uses some battery; force-quitting the app stops auto-change until the next launch. On Dynamic Island devices a compact pill is shown while the card is active.", "Большая карточка со словом на всю ширину экрана блокировки. iOS держит её до 8 часов (после завершения она может остаться ещё до 4 часов). Пока карточка включена, приложение работает в фоне без звука, чтобы слово менялось каждые 1–5 минут — это расходует батарею; принудительное закрытие приложения останавливает автосмену до следующего запуска. На устройствах с Dynamic Island, пока карточка активна, висит компактная плашка."),
        "settings.liveActivityUnavailable": ("Live Activities are turned off for LearnWords in iOS Settings → LearnWords → Live Activities.", "Live Activities для LearnWords выключены в настройках iOS: «Настройки → LearnWords → Live Activities»."),
        "settings.appearanceHeader": ("Card appearance", "Оформление карточки"),
        "settings.fontSize": ("Font size", "Размер шрифта"),
        "settings.fontSizeSmall": ("Small", "Маленький"),
        "settings.fontSizeMedium": ("Medium", "Средний"),
        "settings.fontSizeLarge": ("Large", "Крупный"),
        "settings.fontDesign": ("Font", "Шрифт"),
        "settings.fontDesignSystem": ("System", "Стандарт"),
        "settings.fontDesignRounded": ("Rounded", "Округлый"),
        "settings.fontDesignSerif": ("Serif", "С засечками"),
        "settings.fontDesignMonospaced": ("Monospaced", "Моноширинный"),
        "settings.widgetShowBorder": ("Border", "Рамка"),
        "settings.widgetShowBackground": ("Background", "Подложка"),
        "settings.appearanceFooter": ("The card is drawn by iOS on the Lock Screen: colours are tinted by the system, and the card width is set by the system.", "Карточку рисует iOS на экране блокировки: цвета система тонирует, ширина карточки задаётся системой."),
        "settings.languageHeader": ("Interface language", "Язык интерфейса"),
        "settings.languageFooter": ("English is used by default. The language is also used for card messages.", "По умолчанию — английский. Язык также используется в подсказках карточки."),
        "settings.rotationHeader": ("Word rotation", "Ротация слов"),
        "settings.interval": ("Rotation interval", "Интервал смены"),
        "settings.shuffle": ("Shuffle words", "Перемешивать слова"),
        "settings.showTranslation": ("Show translation", "Показывать перевод"),
        "settings.rotationFooter": ("One word stays no longer than 5 minutes. Words go in a loop: after the last one it starts over. While the card is on, the app keeps running silently in the background, so the word changes on schedule.", "Одно слово показывается не больше 5 минут. Слова идут по кругу: после последнего всё начинается с начала. Пока карточка включена, приложение работает в фоне без звука, поэтому слово меняется по расписанию."),
        "settings.topicsHeader": ("Topics on the card", "Тематики в карточке"),
        "settings.topicsFooter": ("The card shows words only from enabled topics.", "Карточка показывает слова только из включённых тематик."),
        "settings.addWordsFirst": ("Add words — your topics will appear here.", "Добавьте слова — здесь появятся тематики."),
        "settings.enableAll": ("Enable all topics", "Включить все тематики"),
        "settings.previewHeader": ("Lock screen preview", "Предпросмотр на экране блокировки"),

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

        // Помощь: карточка на экране блокировки
        "help.title": ("Help", "Помощь"),
        "help.widgetHeader": ("How to show the card on the lock screen", "Как включить карточку на экране блокировки"),
        "help.widgetStep1": ("Add words on the Words tab or import a file on the Import tab.", "Добавьте слова на вкладке «Слова» или импортируйте файл на вкладке «Импорт»."),
        "help.widgetStep2": ("Open Settings → Lock screen card and turn on Show card.", "Откройте «Настройки → Карточка на экране блокировки» и включите «Показывать карточку»."),
        "help.widgetStep3": ("Lock the iPhone — the card appears under the clock, above notifications.", "Заблокируйте iPhone — карточка появится под часами, над уведомлениями."),
        "help.widgetStep4": ("The word changes by itself on the timer (1 or 5 minutes) in a loop: after the last word it starts over.", "Слово меняется само по таймеру (1 или 5 минут) по кругу: после последнего слова всё начинается с начала."),
        "help.widgetStep5": ("Tap the arrow on the card to switch to the next word right now.", "Нажмите стрелку на карточке, чтобы сразу переключить слово."),
        "help.widgetStep6": ("The card lives up to 8 hours; then turn it on again. While the card is on, the app runs silently in the background.", "Карточка живёт до 8 часов, затем включите её снова. Пока карточка включена, приложение работает в фоне без звука."),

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
        "help.trouble1": ("The card changes words only while it is on and the app hasn't been force-quit. iOS may also end the card after 8 hours.", "Карточка меняет слова только пока она включена и приложение не закрыто принудительно. Ещё iOS может завершить карточку через 8 часов."),
        "help.trouble2": ("Open Settings → Lock screen card: if the toggle is off, turn it on. The arrow on the card switches to the next word.", "Откройте «Настройки → Карточка на экране блокировки»: если тумблер выключен — включите. Стрелка на карточке переключает слово."),
        "help.trouble3": ("Check that the needed topics are enabled in Settings.", "Проверьте, что нужные тематики включены в настройках."),
        "help.trouble4": ("The warning in Settings means the card can't read the app's words: the signing blocks both App Group and Keychain sharing. With a free Apple ID the shared Keychain normally works — update Sideloadly and reinstall the app. With a paid Apple Developer Program or Xcode signing App Groups are used instead.", "Предупреждение в настройках означает, что карточка не может прочитать слова приложения: подпись блокирует и App Group, и общий Keychain. С бесплатным Apple ID обычно работает общий Keychain — обновите Sideloadly и переустановите приложение. С платным Apple Developer Program или подписью через Xcode используется App Group."),

        // Помощь: установка и срок работы
        "help.installHeader": ("Installing without a Mac", "Установка без Mac"),
        "help.install1": ("The build runs in GitHub Actions and is installed with Sideloadly on Windows. See README.md in the repository for the full step-by-step guide.", "Сборка идёт в GitHub Actions, установка — через Sideloadly на Windows. Полная пошаговая инструкция — в файле README.md репозитория."),
        "help.install2": ("After installing, open the app, add words on the Words tab (or import a file on the Import tab) and turn on the lock screen card in Settings.", "После установки откройте приложение, добавьте слова на вкладке «Слова» (или импортируйте файл на вкладке «Импорт») и включите карточку на экране блокировки в настройках."),
        "help.expiryHeader": ("App lifetime on iPhone", "Срок работы приложения на iPhone"),
        "help.expiry": ("With a free Apple ID an app installed via Xcode works on the device for 7 days, then it must be reinstalled. With a paid Apple Developer Program — 1 year.", "С бесплатным Apple ID приложение, установленное через Xcode, работает на устройстве 7 дней, затем его нужно переустановить. С платным Apple Developer Program — 1 год."),
    ]
}
