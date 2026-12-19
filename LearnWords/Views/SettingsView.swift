import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryViewModel

    var body: some View {
        NavigationStack {
            Form {
                if !library.isUsingAppGroup {
                    Section {
                        Label(L10n.t("settings.appGroupWarning"), systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.warning)
                            .font(.footnote)
                    }
                }

                languageSection

                CloudSyncSection()

                Section {
                    Picker(L10n.t("settings.interval"), selection: intervalBinding) {
                        ForEach(AppConfig.intervalOptions) { option in
                            Text(L10n.intervalTitle(option.minutes)).tag(option.seconds)
                        }
                    }
                    Toggle(L10n.t("settings.shuffle"), isOn: shuffleBinding)
                    Toggle(L10n.t("settings.showTranslation"), isOn: showTranslationBinding)
                } header: {
                    Text(L10n.t("settings.rotationHeader"))
                } footer: {
                    Text(L10n.t("settings.rotationFooter"))
                }

                Section {
                    if library.topics.isEmpty {
                        Text(L10n.t("settings.addWordsFirst"))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(library.topics, id: \.self) { topic in
                            Toggle(topic, isOn: topicBinding(topic))
                        }
                        Button(L10n.t("settings.enableAll")) {
                            library.enableAllTopics()
                        }
                        .disabled(library.settings.enabledTopics == nil)
                    }
                } header: {
                    Text(L10n.t("settings.topicsHeader"))
                } footer: {
                    Text(L10n.t("settings.topicsFooter"))
                }

                Section(L10n.t("settings.previewHeader")) {
                    WordPreviewCard(words: library.activeWords, settings: library.settings)
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                }

                Section {
                    Button {
                        library.reloadWidgets()
                    } label: {
                        Label(L10n.t("settings.refreshWidget"), systemImage: "arrow.clockwise")
                    }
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
                    if !words.isEmpty {
                        Text(currentWord(slot: slot).topic)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.secondary)

                if words.isEmpty {
                    Text(L10n.t("preview.noActive"))
                        .font(.headline)
                    Text(L10n.t("preview.noActiveHint"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    let word = currentWord(slot: slot)
                    Text(word.english)
                        .font(.headline)
                    if settings.showTranslation {
                        Text(word.translationOrDefinition)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(L10n.f("preview.nextIn", countdownText(slot: slot, interval: interval, now: context.date)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.softFill)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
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

/// Секция настроек облачной синхронизации: запасной канал «приложение → виджет»
/// для случая, когда App Group недоступен (бесплатный Apple ID, установка без Mac).
struct CloudSyncSection: View {
    @EnvironmentObject private var library: LibraryViewModel

    @State private var config: CloudSyncConfig = CloudSyncConfig.load()
    @State private var isUploading = false
    @State private var uploadMessage: String?

    private var isCloudURLConfigured: Bool {
        !AppConfig.cloudSyncURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Section {
            if !isCloudURLConfigured {
                Label(L10n.t("cloud.notConfigured"), systemImage: "exclamationmark.triangle")
                    .foregroundStyle(Theme.warning)
                    .font(.footnote)
            }
            TextField(L10n.t("cloud.repo"), text: $config.repository)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField(L10n.t("cloud.branch"), text: $config.branch)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField(L10n.t("cloud.path"), text: $config.path)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField(L10n.t("cloud.token"), text: $config.token)
            Button {
                upload()
            } label: {
                if isUploading {
                    HStack {
                        ProgressView()
                        Text(L10n.t("cloud.uploading"))
                    }
                } else {
                    Label(L10n.t("cloud.upload"), systemImage: "icloud.and.arrow.up")
                }
            }
            .disabled(isUploading)
        } header: {
            Text(L10n.t("cloud.header"))
        } footer: {
            Text(L10n.t("cloud.footer"))
        }
        .alert(L10n.t("cloud.alertTitle"), isPresented: messageBinding) {
            Button(L10n.t("common.ok"), role: .cancel) { uploadMessage = nil }
        } message: {
            Text(uploadMessage ?? "")
        }
    }

    private var messageBinding: Binding<Bool> {
        Binding(
            get: { uploadMessage != nil },
            set: { if !$0 { uploadMessage = nil } }
        )
    }

    private func upload() {
        config.save()
        isUploading = true
        Task { @MainActor in
            let snapshot = SyncSnapshot(words: library.words, settings: library.settings)
            do {
                try await CloudSyncService.upload(snapshot: snapshot, config: config)
                library.reloadWidgets()
                uploadMessage = L10n.f("cloud.uploaded", snapshot.words.count)
            } catch {
                uploadMessage = error.localizedDescription
            }
            isUploading = false
        }
    }
}
