import WidgetKit
import SwiftUI

struct WordEntry: TimelineEntry {
    let date: Date
    let english: String
    let translation: String
    let topic: String
    let isEmpty: Bool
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
            return [WordEntry(date: now, english: title, translation: hint, topic: "", isEmpty: true)]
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
            isEmpty: false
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
        VStack(alignment: .leading, spacing: 1) {
            if entry.isEmpty {
                Text(entry.english)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(entry.translation)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "book.closed")
                        .font(.system(size: 10, weight: .semibold))
                    Text(entry.topic)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(entry.english)
                    .font(.system(size: 17, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if !entry.translation.isEmpty {
                    Text(entry.translation)
                        .font(.system(size: 14))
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
