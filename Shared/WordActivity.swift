import ActivityKit
import AppIntents
import Foundation
import SwiftUI

/// Атрибуты Live Activity «Карточка на экране блокировки».
/// Всё изменяемое — в ContentState, поэтому обновления (слово, оформление, язык)
/// не требуют перезапуска карточки.
struct WordActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var english: String
        var translation: String
        /// Номер слота ротации, слово которого показано.
        var slot: Int
        var fontSize: WidgetFontSize
        var fontDesign: WidgetFontDesign
        var showBorder: Bool
        var showBackground: Bool
        var language: String
    }
}

extension WidgetFontDesign {
    /// Гарнитура системного шрифта для SwiftUI.
    var swiftUIDesign: Font.Design {
        switch self {
        case .system: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }
}

extension WidgetFontSize {
    /// Размеры шрифта для большой карточки на экране блокировки (ширина ~371 pt).
    var cardWordSize: CGFloat {
        switch self {
        case .small: return 26
        case .medium: return 32
        case .large: return 38
        }
    }

    var cardTranslationSize: CGFloat {
        switch self {
        case .small: return 15
        case .medium: return 18
        case .large: return 22
        }
    }
}

/// Сборка состояния карточки по тем же правилам, что использует приложение:
/// слова и настройки — из общего снимка (App Group или Keychain), слово — из WordRotator.
enum WordActivityStateBuilder {
    struct Context {
        let settings: AppSettings
        let words: [Word]
        let interval: Int
    }

    /// Контекст из текущих данных; nil — если показывать нечего (нет активных слов).
    static func loadContext() -> Context? {
        let snapshot = WordStore.shared.loadWidgetSnapshot()
        let settings = snapshot.settings
        let words = WordStore.filterAndSort(snapshot.words, settings: settings)
        guard !words.isEmpty else { return nil }
        return Context(settings: settings, words: words, interval: settings.effectiveRotationIntervalSeconds)
    }

    /// Состояние карточки для указанного слота: слово идёт по кругу
    /// (после последнего слова — снова первое).
    static func state(slot: Int, context: Context) -> WordActivityAttributes.ContentState {
        let index = WordRotator.wordIndex(slot: slot, count: context.words.count, shuffle: context.settings.shuffle, seed: context.settings.shuffleSeed)
        let word = context.words[index]
        let settings = context.settings
        return WordActivityAttributes.ContentState(
            english: word.english,
            translation: settings.showTranslation ? word.translationOrDefinition : "",
            slot: slot,
            fontSize: settings.widgetFontSize,
            fontDesign: settings.widgetFontDesign,
            showBorder: settings.widgetShowBorder,
            showBackground: settings.widgetShowBackground,
            language: settings.language
        )
    }

    /// Момент, когда слот `slot` сменяется следующим.
    static func boundaryDate(forSlot slot: Int, interval: Int) -> Date {
        Date(timeIntervalSince1970: Double(slot + 1) * Double(interval))
    }
}

/// Кнопка «Следующее» на карточке: показывает следующее слово по кругу, не открывая
/// приложение (система выполняет интент прямо в процессе расширения-виджета).
struct NextWordIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Next word"

    func perform() async throws -> some IntentResult {
        guard let context = WordActivityStateBuilder.loadContext() else { return .result() }
        let now = Date()
        let currentSlot = WordRotator.slot(for: now, interval: context.interval)
        for activity in Activity<WordActivityAttributes>.activities {
            let shownSlot = activity.content.state.slot
            // Если с последнего показа прошло несколько слотов — догоняем текущий,
            // иначе показываем следующее слово по кругу.
            let nextSlot = currentSlot > shownSlot ? currentSlot : shownSlot + 1
            let newState = WordActivityStateBuilder.state(slot: nextSlot, context: context)
            let boundary = WordActivityStateBuilder.boundaryDate(forSlot: nextSlot, interval: context.interval)
            await activity.update(ActivityContent(state: newState, staleDate: boundary))
        }
        return .result()
    }
}
