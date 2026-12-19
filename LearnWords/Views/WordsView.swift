import SwiftUI

struct WordsView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State private var searchText = ""
    @State private var editorWord: Word?
    @State private var isAddingWord = false
    @State private var showDeleteAllDialog = false

    var body: some View {
        NavigationStack {
            Group {
                if library.words.isEmpty {
                    ContentUnavailableView {
                        Label("Слов пока нет", systemImage: "book.closed")
                    } description: {
                        Text("Нажмите «+», чтобы добавить слово вручную, или импортируйте список на вкладке «Импорт».")
                    }
                } else {
                    wordsList
                }
            }
            .navigationTitle("Слова")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button(role: .destructive) {
                            showDeleteAllDialog = true
                        } label: {
                            Label("Удалить все слова", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .disabled(library.words.isEmpty)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingWord = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Добавить слово")
                }
            }
            .sheet(isPresented: $isAddingWord) {
                WordEditorView(word: nil)
            }
            .sheet(item: $editorWord) { word in
                WordEditorView(word: word)
            }
            .confirmationDialog("Удалить все слова?", isPresented: $showDeleteAllDialog, titleVisibility: .visible) {
                Button("Удалить все", role: .destructive) { library.deleteAllWords() }
                Button("Отмена", role: .cancel) { }
            } message: {
                Text("Это действие нельзя отменить.")
            }
        }
    }

    private var wordsList: some View {
        List {
            ForEach(filteredTopics, id: \.self) { topic in
                let items = filteredWords(in: topic)
                if !items.isEmpty {
                    Section {
                        ForEach(items) { word in
                            Button {
                                editorWord = word
                            } label: {
                                WordRow(word: word)
                            }
                            .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            delete(offsets, in: items)
                        }
                    } header: {
                        HStack {
                            Text(topic)
                            Spacer()
                            Text("\(items.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Поиск слова или перевода")
    }

    private var filteredTopics: [String] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let topics = library.topics
        guard !query.isEmpty else { return topics }
        return topics.filter { topic in
            topic.localizedCaseInsensitiveContains(query) || !filteredWords(in: topic).isEmpty
        }
    }

    private func filteredWords(in topic: String) -> [Word] {
        let items = library.words(in: topic)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { word in
            word.english.localizedCaseInsensitiveContains(query) ||
            word.translation.localizedCaseInsensitiveContains(query) ||
            word.example.localizedCaseInsensitiveContains(query)
        }
    }

    private func delete(_ offsets: IndexSet, in items: [Word]) {
        let ids = Set(offsets.map { items[$0].id })
        library.deleteWords(ids: ids)
    }
}

struct WordRow: View {
    let word: Word

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(word.english)
                .font(.headline)
            Text(word.translation)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !word.example.isEmpty {
                Text(word.example)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}
