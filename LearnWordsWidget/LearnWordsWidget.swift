import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let english: String
    let translation: String
    let topic: String
    let isEmpty: Bool
    // Оформление виджета (приходит из настроек приложения).
    var fontSize: WidgetFontSize = .medium
    var fontDesign: WidgetFontDesign = .system
    var showTopic: Bool = true
    var showBorder: Bool = false
    var showBackground: Bool = false
}

struct WordTimelineProvider: TimelineProvider {
    /// Максимум записей в одном таймлайне.
    private let maxEntries = 96
    /// Горизонт планирования — 24 часа вперёд.
    private let horizonSeconds: TimeInterval = 24 * 60 * 60

    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: Date(), english: "serendipity", translation: "счастливая случайность", topic: "Общая", isEmpty: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (WordEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        completion(makeTimelineEntries(now: Date()).first ?? placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WordEntry>) -> Void) {
        let entries = makeTimelineEntries(now: Date())
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    // MARK: - Построение расписания

    private func makeTimelineEntries(now: Date) -> [WordEntry] {
        let store = WordStore.shared
        let snapshot = store.loadWidgetSnapshot()
        let settings = snapshot.settings
        let words = WordStore.filterAndSort(snapshot.words, settings: settings)

        guard !words.isEmpty else {
            let hasWords = !snapshot.words.isEmpty
            let isRussian = settings.language == "ru"
            let title: String
            let hint: String
            if hasWords {
                title = isRussian ? "Слова скрыты" : "Words hidden"
                hint = isRussian ? "Включите тематики в приложении LearnWords" : "Enable topics in the LearnWords app"
            } else if store.storageMode == .localOnly {
                // Ни App Group, ни общий Keychain недоступны: виджет не может получать данные.
                title = isRussian ? "Виджет не подключён" : "Widget not connected"
                hint = isRussian ? "Переустановите приложение LearnWords" : "Reinstall the LearnWords app"
            } else {
                title = isRussian ? "Нет слов" : "No words"
                hint = isRussian ? "Добавьте слова в приложении LearnWords" : "Add words in the LearnWords app"
            }
            return [WordEntry(
                date: now,
                english: title,
                translation: hint,
                topic: "",
                isEmpty: true,
                fontSize: settings.widgetFontSize,
                fontDesign: settings.widgetFontDesign,
                showTopic: false,
                showBorder: settings.widgetShowBorder,
                showBackground: settings.widgetShowBackground
            )]
        }

        let interval = max(AppConfig.minimumIntervalSeconds, settings.rotationIntervalSeconds)
        let currentSlot = WordRotator.slot(for: now, interval: interval)

        var entries: [WordEntry] = [makeEntry(slot: currentSlot, date: now, words: words, settings: settings)]

        let horizon = now.timeIntervalSince1970 + horizonSeconds
        var slot = currentSlot + 1
        while entries.count < maxEntries {
            let boundary = TimeInterval(slot) * TimeInterval(interval)
            if boundary > horizon { break }
            entries.append(makeEntry(slot: slot, date: Date(timeIntervalSince1970: boundary), words: words, settings: settings))
            slot += 1
        }
        return entries
    }

    private func makeEntry(slot: Int, date: Date, words: [Word], settings: AppSettings) -> WordEntry {
        let index = WordRotator.wordIndex(slot: slot, count: words.count, shuffle: settings.shuffle, seed: settings.shuffleSeed)
        let word = words[index]
        return WordEntry(
            date: date,
            english: word.english,
            translation: settings.showTranslation ? word.translationOrDefinition : "",
            topic: word.topic,
            isEmpty: false,
            fontSize: settings.widgetFontSize,
            fontDesign: settings.widgetFontDesign,
            showTopic: settings.widgetShowTopic,
            showBorder: settings.widgetShowBorder,
            showBackground: settings.widgetShowBackground
        )
    }
}

struct WordWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry

    var body: some View {
        content
            .widgetURL(URL(string: "\(AppConfig.deepLinkScheme)://open"))
            .containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryInline:
            Text(inlineText)
        default:
            rectangularContent
        }
    }

    private var inlineText: String {
        if entry.isEmpty { return entry.english }
        if entry.translation.isEmpty { return entry.english }
        return "\(entry.english) — \(entry.translation)"
    }

    private var rectangularContent: some View {
        styledContent
            .padding(contentInset)
            .overlay {
                if entry.showBorder {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.55), lineWidth: 1)
                }
            }
            .background {
                if entry.showBackground {
                    AccessoryWidgetBackground()
                }
            }
    }

    /// Небольшой отступ, чтобы текст не прилипал к рамке/подложке.
    private var contentInset: CGFloat {
        (entry.showBorder || entry.showBackground) ? 6 : 0
    }

    // MARK: - Оформление

    private var wordFontSize: CGFloat {
        switch entry.fontSize {
        case .small: return 15
        case .medium: return 17
        case .large: return 21
        }
    }

    private var translationFontSize: CGFloat {
        switch entry.fontSize {
        case .small: return 12
        case .medium: return 14
        case .large: return 16
        }
    }

    private var topicFontSize: CGFloat {
        switch entry.fontSize {
        case .small: return 10
        case .medium: return 11
        case .large: return 12
        }
    }

    private var fontDesignValue: Font.Design {
        switch entry.fontDesign {
        case .system: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }

    @ViewBuilder
    private var styledContent: some View {
        VStack(alignment: .leading, spacing: entry.fontSize == .large ? 2 : 1) {
            if entry.isEmpty {
                Text(entry.english)
                    .font(.system(size: wordFontSize, weight: .semibold, design: fontDesignValue))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(entry.translation)
                    .font(.system(size: translationFontSize, design: fontDesignValue))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            } else {
                if entry.showTopic {
                    HStack(spacing: 4) {
                        Image(systemName: "book.closed")
                            .font(.system(size: topicFontSize - 1, weight: .semibold))
                        Text(entry.topic)
                            .font(.system(size: topicFontSize, weight: .medium, design: fontDesignValue))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Text(entry.english)
                    .font(.system(size: wordFontSize, weight: .semibold, design: fontDesignValue))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !entry.translation.isEmpty {
                    Text(entry.translation)
                        .font(.system(size: translationFontSize, design: fontDesignValue))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LockScreenWordWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: AppConfig.widgetKind, provider: WordTimelineProvider()) { entry in
            WordWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("LearnWords")
        .description("Rotating English words for the lock screen. / Английские слова на экране блокировки.")
        .supportedFamilies([.accessoryRectangular, .accessoryInline])
    }
}

@main
struct LearnWordsWidgetBundle: WidgetBundle {
    var body: some Widget {
        LockScreenWordWidget()
    }
}
