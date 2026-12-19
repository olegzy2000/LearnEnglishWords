import SwiftUI

struct WordEditorView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @Environment(\.dismiss) private var dismiss

    /// nil — создание нового слова, иначе редактирование переданного.
    let word: Word?

    @State private var topic = ""
    @State private var english = ""
    @State private var translation = ""
    @State private var example = ""
    @State private var exampleTranslation = ""

    private var isEditing: Bool { word != nil }

    private var canSave: Bool {
        !english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Тематика") {
                    TextField("Например: Еда, Путешествия", text: $topic)
                        .textInputAutocapitalization(.sentences)
                    if !library.topics.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(library.topics, id: \.self) { item in
                                    Button {
                                        topic = item
                                    } label: {
                                        Text(item)
                                            .font(.caption)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(topic == item ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.15))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    TextField("Английское слово или фраза", text: $english)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Перевод", text: $translation)
                } header: {
                    Text("Слово")
                } footer: {
                    Text("Если тематика не указана, слово попадёт в «\(AppConfig.defaultTopic)».")
                }

                Section("Пример (необязательно)") {
                    TextField("I have breakfast at 8 am.", text: $example, axis: .vertical)
                        .lineLimit(1...3)
                        .textInputAutocapitalization(.sentences)
                    TextField("Я завтракаю в 8 утра.", text: $exampleTranslation, axis: .vertical)
                        .lineLimit(1...3)
                }
            }
            .navigationTitle(isEditing ? "Редактирование" : "Новое слово")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear(perform: loadInitialValues)
        }
    }

    private func loadInitialValues() {
        guard let word else { return }
        topic = word.topic
        english = word.english
        translation = word.translation
        example = word.example
        exampleTranslation = word.exampleTranslation
    }

    private func save() {
        let cleanTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTopic = cleanTopic.isEmpty ? AppConfig.defaultTopic : cleanTopic
        let newWord = Word(
            id: word?.id ?? UUID(),
            topic: finalTopic,
            english: english.trimmingCharacters(in: .whitespacesAndNewlines),
            translation: translation.trimmingCharacters(in: .whitespacesAndNewlines),
            example: example.trimmingCharacters(in: .whitespacesAndNewlines),
            exampleTranslation: exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: word?.createdAt ?? Date()
        )
        if isEditing {
            library.updateWord(newWord)
        } else {
            library.addWord(newWord)
        }
        dismiss()
    }
}
