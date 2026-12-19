import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryViewModel

    var body: some View {
        NavigationStack {
            Form {
                if library.storageMode == .sharedKeychain {
                    Section {
                        Label(L10n.t("settings.storageKeychain"), systemImage: "checkmark.seal")
                            .foregroundStyle(Theme.textSecondary)
                            .font(.footnote)
                            .brandRowBackground()
                    } footer: {
                        Text(L10n.f("settings.storageKeychainFooter", library.sharedKeychainGroups))
                    }
                } else if library.storageMode == .localOnly {
                    Section {
                        Label(L10n.t("settings.appGroupWarning"), systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.warning)
                            .font(.footnote)
                            .brandRowBackground()
                    }
                }

                languageSection

                Section {
                    Picker(L10n.t("settings.interval"), selection: intervalBinding) {
                        ForEach(AppConfig.intervalOptions) { option in
                            Text(L10n.intervalTitle(option.minutes)).tag(option.seconds)
                        }
                    }
                    .brandRowBackground()
                    Toggle(L10n.t("settings.shuffle"), isOn: shuffleBinding)
                        .brandRowBackground()
                    Toggle(L10n.t("settings.showTranslation"), isOn: showTranslationBinding)
                        .brandRowBackground()
                } header: {
                    Text(L10n.t("settings.rotationHeader"))
                } footer: {
                    Text(L10n.t("settings.rotationFooter"))
                }

                appearanceSection

                Section {
                    if library.topics.isEmpty {
                        Text(L10n.t("settings.addWordsFirst"))
                            .foregroundStyle(Theme.textSecondary)
                            .brandRowBackground()
                    } else {
                        ForEach(library.topics, id: \.self) { topic in
                            Toggle(topic, isOn: topicBinding(topic))
                                .brandRowBackground()
                        }
                        Button(L10n.t("settings.enableAll")) {
                            library.enableAllTopics()
                        }
                        .disabled(library.settings.enabledTopics == nil)
                        .brandRowBackground()
                    }
                } header: {
                    Text(L10n.t("settings.topicsHeader"))
                } footer: {
                    Text(L10n.t("settings.topicsFooter"))
                }

                Section(L10n.t("settings.previewHeader")) {
                    WordPreviewCard(words: library.activeWords, settings: library.settings)
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                        .brandRowBackground()
                }

                Section {
                    Button {
                        library.reloadWidgets()
                    } label: {
                        Label(L10n.t("settings.refreshWidget"), systemImage: "arrow.clockwise")
                    }
                    .brandRowBackground()
                } footer: {
                    Text(L10n.t("settings.refreshFooter"))
                }
            }
            .brandFormBackground()
            .tint(Theme.primary)
            .navigationTitle(L10n.t("settings.title"))
        }
    }

    // MARK: - Язык интерфейса

    private var languageSection: some View {
        Section {
            Picker(L10n.t("settings.languageHeader"), selection: languageBinding) {
                Text("English").tag("en")
                Text("Русский").tag("ru")
            }
            .pickerStyle(.segmented)
            .brandRowBackground()
        } header: {
            Text(L10n.t("settings.languageHeader"))
        } footer: {
            Text(L10n.t("settings.languageFooter"))
        }
    }

    private var languageBinding: Binding<String> {
        Binding(
            get: { library.settings.language },
            set: { newValue in
                library.updateSettings { $0.language = newValue }
            }
        )
    }

    // MARK: - Оформление виджета

    private var appearanceSection: some View {
        Section {
            Picker(L10n.t("settings.fontSize"), selection: fontSizeBinding) {
                ForEach(WidgetFontSize.allCases, id: \.self) { size in
                    Text(fontSizeLabel(size)).tag(size)
                }
            }
            .pickerStyle(.segmented)
            .brandRowBackground()
            Picker(L10n.t("settings.fontDesign"), selection: fontDesignBinding) {
                ForEach(WidgetFontDesign.allCases, id: \.self) { design in
                    Text(fontDesignLabel(design)).tag(design)
                }
            }
            .brandRowBackground()
            Toggle(L10n.t("settings.widgetShowTopic"), isOn: showTopicBinding)
                .brandRowBackground()
            Toggle(L10n.t("settings.widgetShowBorder"), isOn: showBorderBinding)
                .brandRowBackground()
            Toggle(L10n.t("settings.widgetShowBackground"), isOn: showBackgroundBinding)
                .brandRowBackground()
        } header: {
            Text(L10n.t("settings.appearanceHeader"))
        } footer: {
            Text(L10n.t("settings.appearanceFooter"))
        }
    }

    private func fontSizeLabel(_ size: WidgetFontSize) -> String {
        switch size {
        case .small: return L10n.t("settings.fontSizeSmall")
        case .medium: return L10n.t("settings.fontSizeMedium")
        case .large: return L10n.t("settings.fontSizeLarge")
        }
    }

    private func fontDesignLabel(_ design: WidgetFontDesign) -> String {
        switch design {
        case .system: return L10n.t("settings.fontDesignSystem")
        case .rounded: return L10n.t("settings.fontDesignRounded")
        case .serif: return L10n.t("settings.fontDesignSerif")
        case .monospaced: return L10n.t("settings.fontDesignMonospaced")
        }
    }

    private var fontSizeBinding: Binding<WidgetFontSize> {
        Binding(
            get: { library.settings.widgetFontSize },
            set: { newValue in library.updateSettings { $0.widgetFontSize = newValue } }
        )
    }

    private var fontDesignBinding: Binding<WidgetFontDesign> {
        Binding(
            get: { library.settings.widgetFontDesign },
            set: { newValue in library.updateSettings { $0.widgetFontDesign = newValue } }
        )
    }

    private var showTopicBinding: Binding<Bool> {
        Binding(
            get: { library.settings.widgetShowTopic },
            set: { newValue in library.updateSettings { $0.widgetShowTopic = newValue } }
        )
    }

    private var showBorderBinding: Binding<Bool> {
        Binding(
            get: { library.settings.widgetShowBorder },
            set: { newValue in library.updateSettings { $0.widgetShowBorder = newValue } }
        )
    }

    private var showBackgroundBinding: Binding<Bool> {
        Binding(
            get: { library.settings.widgetShowBackground },
            set: { newValue in library.updateSettings { $0.widgetShowBackground = newValue } }
        )
    }

    // MARK: - Привязки настроек

    private var intervalBinding: Binding<Int> {
        Binding(
            get: { library.settings.rotationIntervalSeconds },
            set: { newValue in
                library.updateSettings { $0.rotationIntervalSeconds = newValue }
            }
        )
    }

    private var shuffleBinding: Binding<Bool> {
        Binding(
            get: { library.settings.shuffle },
            set: { newValue in library.setShuffle(newValue) }
        )
    }

    private var showTranslationBinding: Binding<Bool> {
        Binding(
            get: { library.settings.showTranslation },
            set: { newValue in
                library.updateSettings { $0.showTranslation = newValue }
            }
        )
    }

    private func topicBinding(_ topic: String) -> Binding<Bool> {
        Binding(
            get: { library.isTopicEnabled(topic) },
            set: { newValue in library.setTopicEnabled(topic, enabled: newValue) }
        )
    }
}

/// Живой предпросмотр: показывает текущее слово по той же логике, что и виджет,
/// и обратный отсчёт до смены.
struct WordPreviewCard: View {
    let words: [Word]
    let settings: AppSettings

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            let interval = max(AppConfig.minimumIntervalSeconds, settings.rotationIntervalSeconds)
            let slot = WordRotator.slot(for: context.date, interval: interval)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                    Text(context.date, style: .time)
                        .font(.caption)
                    Spacer()
                    if !words.isEmpty, settings.widgetShowTopic {
                        Text(currentWord(slot: slot).topic)
                            .font(.system(size: topicFontSize, weight: .medium, design: displayDesign))
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.secondary)

                if words.isEmpty {
                    Text(L10n.t("preview.noActive"))
                        .font(.system(size: wordFontSize, weight: .semibold, design: displayDesign))
                    Text(L10n.t("preview.noActiveHint"))
                        .font(.system(size: translationFontSize, design: displayDesign))
                        .foregroundStyle(.secondary)
                } else {
                    let word = currentWord(slot: slot)
                    Text(word.english)
                        .font(.system(size: wordFontSize, weight: .semibold, design: displayDesign))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if settings.showTranslation {
                        Text(word.translationOrDefinition)
                            .font(.system(size: translationFontSize, design: displayDesign))
                            .foregroundStyle(.secondary)
                    }
                    Text(L10n.f("preview.nextIn", countdownText(slot: slot, interval: interval, now: context.date)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(settings.widgetShowBackground ? Theme.softFill : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(settings.widgetShowBorder ? Theme.primaryMid.opacity(0.6) : Color.clear, lineWidth: 1)
            )
        }
    }

    // MARK: - Оформление (как в виджете на экране блокировки)

    private var displayDesign: Font.Design {
        switch settings.widgetFontDesign {
        case .system: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }

    private var wordFontSize: CGFloat {
        switch settings.widgetFontSize {
        case .small: return 15
        case .medium: return 17
        case .large: return 21
        }
    }

    private var translationFontSize: CGFloat {
        switch settings.widgetFontSize {
        case .small: return 12
        case .medium: return 14
        case .large: return 16
        }
    }

    private var topicFontSize: CGFloat {
        switch settings.widgetFontSize {
        case .small: return 10
        case .medium: return 11
        case .large: return 12
        }
    }

    private func currentWord(slot: Int) -> Word {
        let index = WordRotator.wordIndex(slot: slot, count: words.count, shuffle: settings.shuffle, seed: settings.shuffleSeed)
        return words[index]
    }

    private func countdownText(slot: Int, interval: Int, now: Date) -> String {
        let nextBoundary = TimeInterval(slot + 1) * TimeInterval(interval)
        let remaining = max(0, Int((nextBoundary - now.timeIntervalSince1970).rounded(.up)))
        let minutes = remaining / 60
        let seconds = remaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}
