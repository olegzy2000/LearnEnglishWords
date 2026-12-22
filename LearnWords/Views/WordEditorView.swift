import SwiftUI

struct WordEditorView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss

    /// nil — создание нового слова, иначе редактирование переданного.
    let word: Word?

    @State private var topic = ""
    @State private var english = ""
    @State private var definition = ""
    @State private var translation = ""

    /// Английское слово, с которым форма открылась: для него подсказки не запрашиваем.
    @State private var initialEnglish = ""
    /// Вариант автозаполнения: перевод (Google Translate) и определение (dictionaryapi.dev).
    @State private var lookup: WordLookupService.LookupResult?
    /// Текущая задача поиска подсказок — отменяется при новом вводе.
    @State private var lookupTask: Task<Void, Never>?
    /// Найденный дубль: показываем алерт и не сохраняем слово.
    @State private var duplicateWord: Word?

    private var isEditing: Bool { word != nil }

    private var canSave: Bool {
        let cleanEnglish = english.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDefinition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        return !cleanEnglish.isEmpty && (!cleanDefinition.isEmpty || !cleanTranslation.isEmpty)
    }

    /// Уже существующее слово с таким же английским текстом (дубль).
    private var duplicateCandidate: Word? {
        library.existingWord(english: english, excluding: word?.id)
    }

    /// Существующие тематики, подходящие под введённый текст (по подстроке).
    private var topicSuggestions: [String] {
        let query = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return library.topics }
        return library.topics.filter { $0.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            Form {
                topicSection
                wordSection
                autofillSection
            }
            .brandFormBackground()
            .tint(Theme.primary)
            .navigationTitle(isEditing ? L10n.t("editor.titleEdit") : L10n.t("editor.titleNew"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.t("common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t("common.save")) { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: loadInitialValues)
            .onChange(of: english) { _, newValue in
                // Для слова, с которым форма открылась, подсказки не запрашиваем.
                if newValue.trimmingCharacters(in: .whitespacesAndNewlines) == initialEnglish {
                    lookupTask?.cancel()
                    lookup = nil
                    return
                }
                scheduleLookup(for: newValue)
            }
            .onDisappear {
                lookupTask?.cancel()
            }
            .alert(L10n.t("editor.duplicateTitle"), isPresented: duplicateBinding, presenting: duplicateWord) { _ in
                Button(L10n.t("common.ok"), role: .cancel) { duplicateWord = nil }
            } message: { existing in
                let value = existing.translationOrDefinition
                Text(L10n.f("editor.duplicateMessage",
                            existing.topic,
                            value.isEmpty ? L10n.t("editor.duplicateEmptyValue") : value))
            }
        }
    }

    // MARK: - Секции

    private var topicSection: some View {
        Section {
            TextField(L10n.t("editor.topicPlaceholder"), text: $topic)
                .textInputAutocapitalization(.sentences)
                .brandRowBackground()
            if !topicSuggestions.isEmpty {
                topicSuggestionsRow
            }
        } header: {
            Text(L10n.t("editor.topicHeader"))
        }
    }

    /// Подсказки из уже существующих тематик (совпадение по подстроке).
    private var topicSuggestionsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(topicSuggestions, id: \.self) { item in
                    Button {
                        topic = item
                    } label: {
                        ChipLabel(title: item, isOn: topic == item)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
        .brandRowBackground()
    }

    private var wordSection: some View {
        Section {
            TextField(L10n.t("editor.englishPlaceholder"), text: $english)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(.body, design: .rounded).weight(.semibold))
                .brandRowBackground()
            if let duplicate = duplicateCandidate {
                Label(L10n.f("editor.duplicateHint", duplicate.topic), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
                    .brandRowBackground()
            }
            TextField(L10n.t("editor.definitionPlaceholder"), text: $definition, axis: .vertical)
                .lineLimit(2...4)
                .textInputAutocapitalization(.sentences)
                .brandRowBackground()
            TextField(L10n.t("editor.translationPlaceholder"), text: $translation)
                .brandRowBackground()
        } header: {
            Text(L10n.t("editor.wordHeader"))
        }
    }

    // MARK: - Автозаполнение из внешних сервисов

    /// Предложение автозаполнения для одного пустого поля.
    private struct AutofillOffer: Identifiable {
        enum Target: Hashable {
            case definition, translation
        }

        let target: Target
        let title: String
        let value: String

        var id: Target { target }
    }

    /// Что можно подставить в пустые поля: определение (dictionaryapi.dev)
    /// и перевод (Google Translate). Заполненные пользователем поля не трогаем.
    private var autofillOffers: [AutofillOffer] {
        guard let lookup else { return [] }
        var offers: [AutofillOffer] = []
        if !lookup.definition.isEmpty, definition.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            offers.append(AutofillOffer(target: .definition,
                                        title: L10n.t("editor.fieldDefinition"),
                                        value: lookup.definition))
        }
        if !lookup.translation.isEmpty, translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            offers.append(AutofillOffer(target: .translation,
                                        title: L10n.t("editor.fieldTranslation"),
                                        value: lookup.translation))
        }
        return offers
    }

    @ViewBuilder
    private var autofillSection: some View {
        let offers = autofillOffers
        if !offers.isEmpty {
            Section {
                ForEach(offers) { offer in
                    Button {
                        apply(offer)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(offer.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.primaryMid)
                            Text(offer.value)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .brandRowBackground()
                }
            } header: {
                Text(L10n.t("editor.autofillHeader"))
            }
        }
    }

    private func apply(_ offer: AutofillOffer) {
        switch offer.target {
        case .definition: definition = offer.value
        case .translation: translation = offer.value
        }
    }

    // MARK: - Действия

    private func loadInitialValues() {
        guard let word else { return }
        topic = word.topic
        english = word.english
        definition = word.definition
        translation = word.translation
        initialEnglish = word.english
    }

    /// Запрос подсказок с паузой, чтобы не дёргать сервисы на каждую букву.
    private func scheduleLookup(for text: String) {
        lookupTask?.cancel()
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        lookup = nil
        guard query.count >= 2 else { return }
        lookupTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let result = await WordLookupService.lookup(for: query)
            guard !Task.isCancelled else { return }
            lookup = result.isEmpty ? nil : result
        }
    }

    private func save() {
        let cleanEnglish = english.trimmingCharacters(in: .whitespacesAndNewlines)
        // Проверяем дубль до сохранения: одно и то же слово не добавляем дважды.
        if let existing = library.existingWord(english: cleanEnglish, excluding: word?.id) {
            duplicateWord = existing
            return
        }
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTopic = cleanTopic.isEmpty ? L10n.defaultTopic : cleanTopic
        // При редактировании сохраняем прогресс изучения, избранное и примеры.
        var newWord = word ?? Word()
        newWord.topic = finalTopic
        newWord.english = cleanEnglish
        newWord.definition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        newWord.translation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        if isEditing {
            library.updateWord(newWord)
        } else {
            library.addWord(newWord)
        }
        dismiss()
    }

    private var duplicateBinding: Binding<Bool> {
        Binding(
            get: { duplicateWord != nil },
            set: { if !$0 { duplicateWord = nil } }
        )
    }
}

