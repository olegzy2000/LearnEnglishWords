import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var library: LibraryViewModel

    var body: some View {
        NavigationStack {
            Form {
                if !library.isUsingAppGroup {
                    Section {
                        Label("App Group недоступен: виджет не увидит слова напрямую. Настройте «Облачную синхронизацию» ниже (см. README).", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }

                CloudSyncSection()

                Section {
                    Picker("Интервал смены", selection: intervalBinding) {
                        ForEach(AppConfig.intervalOptions) { option in
                            Text(option.title).tag(option.seconds)
                        }
                    }
                    Toggle("Перемешивать слова", isOn: shuffleBinding)
                    Toggle("Показывать перевод", isOn: showTranslationBinding)
                } header: {
                    Text("Ротация слов")
                } footer: {
                    Text("Виджет сам меняет слово по расписанию. Интервалы меньше 15 минут могут срабатывать с задержкой: момент обновления выбирает iOS.")
                }

                Section {
                    if library.topics.isEmpty {
                        Text("Добавьте слова — здесь появятся тематики.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(library.topics, id: \.self) { topic in
                            Toggle(topic, isOn: topicBinding(topic))
                        }
                        Button("Включить все тематики") {
                            library.enableAllTopics()
                        }
                        .disabled(library.settings.enabledTopics == nil)
                    }
                } header: {
                    Text("Тематики в виджете")
                } footer: {
                    Text("Виджет показывает слова только из включённых тематик.")
                }

                Section("Предпросмотр на экране блокировки") {
                    WordPreviewCard(words: library.activeWords, settings: library.settings)
                        .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                }

                Section {
                    Button {
                        library.reloadWidgets()
                    } label: {
                        Label("Обновить виджет сейчас", systemImage: "arrow.clockwise")
                    }
                } footer: {
                    Text("Если на экране блокировки слово не поменялось — нажмите эту кнопку.")
                }
            }
            .navigationTitle("Настройки")
        }
    }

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
                    Text("Нет активных слов")
                        .font(.headline)
                    Text("Добавьте слова или включите тематики выше.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    let word = currentWord(slot: slot)
                    Text(word.english)
                        .font(.headline)
                    if settings.showTranslation {
                        Text(word.translation)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text("Следующее слово через \(countdownText(slot: slot, interval: interval, now: context.date))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemBackground))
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
                Label("В Shared/Word.swift не заполнен AppConfig.cloudSyncURLString — виджет не сможет скачать слова из облака. Инструкция в README.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .font(.footnote)
            }
            TextField("Репозиторий GitHub (логин/репозиторий)", text: $config.repository)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Ветка", text: $config.branch)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Путь к файлу", text: $config.path)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Токен GitHub (fine-grained, Contents: Read and write)", text: $config.token)
            Button {
                upload()
            } label: {
                if isUploading {
                    HStack {
                        ProgressView()
                        Text("Выгружаю…")
                    }
                } else {
                    Label("Выгрузить слова и настройки в облако", systemImage: "icloud.and.arrow.up")
                }
            }
            .disabled(isUploading)
        } header: {
            Text("Облачная синхронизация")
        } footer: {
            Text("Нужна только если App Group недоступен (бесплатный Apple ID). Приложение выгружает слова в ваш публичный репозиторий GitHub, виджет скачивает их по ссылке из AppConfig.cloudSyncURLString. Токен хранится только на устройстве.")
        }
        .alert("Синхронизация", isPresented: messageBinding) {
            Button("OK", role: .cancel) { uploadMessage = nil }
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
                uploadMessage = "Выгружено слов: \(snapshot.words.count). Виджет обновится в ближайшие минуты (проверьте экран блокировки)."
            } catch {
                uploadMessage = error.localizedDescription
            }
            isUploading = false
        }
    }
}
