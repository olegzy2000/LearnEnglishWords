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

    private var isEditing: Bool { word != nil }

    private var canSave: Bool {
        let cleanEnglish = english.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDefinition = definition.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        return !cleanEnglish.isEmpty && (!cleanDefinition.isEmpty || !cleanTranslation.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Form {
                topicSection
                wordSection
                exampleSection
            }
            .brandFormBackground()
            .tint(Theme.primaryMid)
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
        }
    }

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
                .brandRowBackground()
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

    private func loadInitialValues() {
        guard let word else { return }
        topic = word.topic
        english = word.english
        definition = word.definition
        translation = word.translation
        example = word.example
        exampleTranslation = word.exampleTranslation
    }

    private func save() {
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTopic = cleanTopic.isEmpty ? L10n.defaultTopic : cleanTopic
        // Сохраняем прогресс изучения и избранное при редактировании.
        var newWord = word ?? Word()
        newWord.topic = finalTopic
        newWord.english = english.trimmingCharacters(in: .whitespacesAndNewlines)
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
}
