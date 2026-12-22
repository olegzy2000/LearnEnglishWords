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
    @State private var example = ""
    @State private var exampleTranslation = ""

    /// Английское слово, с которым форма открылась: для него подсказки не запрашиваем.
    @State private var initialEnglish = ""
    /// Варианты автодополнения английского слова (Datamuse).
    @State private var suggestions: [WordLookupService.Suggestion] = []
    /// Вариант автозаполнения: перевод (Google Translate) и определение (dictionaryapi.dev).
    @State private var lookup: WordLookupService.LookupResult?
    /// Текущая задача поиска подсказок — отменяется при новом вводе.
    @State private var lookupTask: Task<Void, Never>?
    /// Найденный дубль: показываем алерт и не сохраняем слово.
    @State private var duplicateWord: Word?

    @FocusState private var isEnglishFocused: Bool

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

    var body: some View {
        NavigationStack {
            Form {
                topicSection
                wordSection
                autofillSection
                exampleSection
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
                    suggestions = []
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
            if !library.topics.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(library.topics, id: \.self) { item in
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
        } header: {
            Text(L10n.t("editor.topicHeader"))
        } footer: {
            Text(L10n.f("editor.topicFooter", L10n.defaultTopic))
        }
    }

    private var wordSection: some View {
        Section {
            TextField(L10n.t("editor.englishPlaceholder"), text: $english)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(.body, design: .rounded).weight(.semibold))
                .focused($isEnglishFocused)
                .brandRowBackground()
            if let duplicate = duplicateCandidate {
                Label(L10n.f("editor.duplicateHint", duplicate.topic), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.warning)
                    .brandRowBackground()
            }
            if isEnglishFocused && !suggestions.isEmpty {
                suggestionsRow
            }
            TextField(L10n.t("editor.definitionPlaceholder"), text: $definition, axis: .vertical)
                .lineLimit(2...4)
                .textInputAutocapitalization(.sentences)
                .brandRowBackground()
            TextField(L10n.t("editor.translationPlaceholder"), text: $translation)
                .brandRowBackground()
        } header: {
            Text(L10n.t("editor.wordHeader"))
        } footer: {
            Text(L10n.t("editor.wordFooter"))
        }
    }

    /// Чипы автодополнения под полем английского слова.
    private var suggestionsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions) { suggestion in
                    Button {
                        applySuggestion(suggestion)
                    } label: {
                        ChipLabel(title: suggestion.word, isOn: false)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
        .brandRowBackground()
    }

    // MARK: - Автозаполнение из внешних сервисов

    /// Предложение автозаполнения для одного пустого поля.
    private struct AutofillOffer: Identifiable {
        enum Target: Hashable {
            case definition, translation, example, exampleTranslation
        }

        let target: Target
        let title: String
        let value: String

        var id: Target { target }
    }

    /// Что можно подставить в пустые поля: определение и пример (dictionaryapi.dev)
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
        if !lookup.example.isEmpty, example.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            offers.append(AutofillOffer(target: .example,
                                        title: L10n.t("editor.fieldExample"),
                                        value: lookup.example))
        }
        if !lookup.exampleTranslation.isEmpty,
           exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            offers.append(AutofillOffer(target: .exampleTranslation,
                                        title: L10n.t("editor.fieldExampleTranslation"),
                                        value: lookup.exampleTranslation))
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
            } footer: {
                Text(L10n.t("editor.autofillFooter"))
            }
        }
    }

    private func apply(_ offer: AutofillOffer) {
        switch offer.target {
        case .definition: definition = offer.value
        case .translation: translation = offer.value
        case .example: example = offer.value
        case .exampleTranslation: exampleTranslation = offer.value
        }
    }

    private var exampleSection: some View {
        Section(L10n.t("editor.exampleHeader")) {
            TextField(L10n.t("editor.examplePlaceholder"), text: $example, axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.sentences)
                .brandRowBackground()
            TextField(L10n.t("editor.exampleTranslationPlaceholder"), text: $exampleTranslation, axis: .vertical)
                .lineLimit(1...3)
                .brandRowBackground()
        }
    }

    // MARK: - Действия

    private func loadInitialValues() {
        guard let word else { return }
        topic = word.topic
        english = word.english
        definition = word.definition
        translation = word.translation
        example = word.example
        exampleTranslation = word.exampleTranslation
        initialEnglish = word.english
    }

    /// Запрос подсказок с паузой, чтобы не дёргать сервисы на каждую букву.
    private func scheduleLookup(for text: String) {
        lookupTask?.cancel()
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        suggestions = []
        lookup = nil
        guard query.count >= 2 else { return }
        lookupTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            let response = await WordLookupService.lookup(for: query)
            guard !Task.isCancelled else { return }
            suggestions = response.suggestions.filter { $0.word.caseInsensitiveCompare(query) != .orderedSame }
            lookup = response.result.isEmpty ? nil : response.result
        }
    }

    /// Тап по подсказке: подставляем слово — дальше подтянутся определение и перевод.
    private func applySuggestion(_ suggestion: WordLookupService.Suggestion) {
        suggestions = []
        english = suggestion.word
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
        // Сохраняем прогресс изучения и избранное при редактировании.
        var newWord = word ?? Word()
        newWord.topic = finalTopic
        newWord.english = cleanEnglish
        newWord.definition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        newWord.translation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        newWord.example = example.trimmingCharacters(in: .whitespacesAndNewlines)
        newWord.exampleTranslation = exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines)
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

