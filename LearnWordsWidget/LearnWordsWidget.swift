import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Live Activity «Карточка на экране блокировки»: слово и перевод на всю ширину.
struct WordLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WordActivityAttributes.self) { context in
            WordActivityLockScreenContent(state: context.state)
                .widgetURL(URL(string: "\(AppConfig.deepLinkScheme)://open"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "book.closed.fill")
                        .font(.title3)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    NextWordActivityButton(state: context.state)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    WordActivityTexts(
                        state: context.state,
                        wordSize: 20,
                        translationSize: 14,
                        centered: false
                    )
                    .padding(.horizontal, 4)
                    .padding(.bottom, 4)
                }
            } compactLeading: {
                Image(systemName: "book.closed.fill")
            } compactTrailing: {
                Text(context.state.english)
                    .font(.caption2)
                    .lineLimit(1)
                    .frame(maxWidth: 44, alignment: .trailing)
            } minimal: {
                Image(systemName: "book.closed.fill")
            }
        }
    }
}

@main
struct LearnWordsWidgetBundle: WidgetBundle {
    var body: some Widget {
        WordLiveActivity()
    }
}

/// Тексты карточки: слово и перевод с учётом размера и гарнитуры из настроек.
private struct WordActivityTexts: View {
    let state: WordActivityAttributes.ContentState
    let wordSize: CGFloat
    let translationSize: CGFloat
    let centered: Bool

    var body: some View {
        VStack(alignment: centered ? .center : .leading, spacing: 2) {
            Text(state.english)
                .font(.system(size: wordSize, weight: .semibold, design: state.fontDesign.swiftUIDesign))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            if !state.translation.isEmpty {
                Text(state.translation)
                    .font(.system(size: translationSize, design: state.fontDesign.swiftUIDesign))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }
}

/// Карточка на экране блокировки (и баннер на домашнем экране устройств без Dynamic Island).
private struct WordActivityLockScreenContent: View {
    let state: WordActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            WordActivityTexts(
                state: state,
                wordSize: state.fontSize.cardWordSize,
                translationSize: state.fontSize.cardTranslationSize,
                centered: false
            )
            NextWordActivityButton(state: state)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .overlay {
            if state.showBorder {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.primary.opacity(0.35), lineWidth: 1)
            }
        }
        .modifier(ActivityTintModifier(enabled: state.showBackground))
    }
}

/// «Подложка»: затемнённая системная подложка карточки (по умолчанию — системная).
private struct ActivityTintModifier: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.activityBackgroundTint(Color.black.opacity(0.4))
        } else {
            content
        }
    }
}

/// Кнопка «Следующее»: следующее слово по кругу, без открытия приложения.
private struct NextWordActivityButton: View {
    let state: WordActivityAttributes.ContentState

    var body: some View {
        Button(intent: NextWordIntent()) {
            Image(systemName: "arrow.right.circle.fill")
                .font(.system(size: 30))
                .symbolRenderingMode(.hierarchical)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(state.language == "ru" ? "Следующее слово" : "Next word"))
    }
}
