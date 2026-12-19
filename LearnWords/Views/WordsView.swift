import SwiftUI

struct WordsView: View {
    @EnvironmentObject private var library: LibraryViewModel
    @State private var searchText = ""
    @State private var selectedTopic: String? = nil
    @State private var editorWord: Word?
    @State private var isAddingWord = false
    @State private var showDeleteAllDialog = false
    @State private var favoritesOnly = false
    @State private var exportURL: URL?

    private var sourceWords: [Word] {
        favoritesOnly ? library.words.filter { $0.isFavorite } : library.words
    }

    var body: some View {
        NavigationStack {
            Group {
                if sourceWords.isEmpty {
                    emptyState
                } else {
                    wordsList
                }
            }
            .navigationTitle(L10n.t("words.title"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Toggle(isOn: $favoritesOnly) {
                            Label(L10n.t("words.favOnly"), systemImage: "star")
                        }
                        Divider()
                        if let exportURL {
                            ShareLink(item: exportURL) {
                                Label(L10n.t("export.menu"), systemImage: "square.and.arrow.up")
                            }
                        }
                        Divider()
                        Button(role: .destructive) {
                            showDeleteAllDialog = true
                        } label: {
                            Label(L10n.t("words.deleteAllMenu"), systemImage: "trash")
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
                    .accessibilityLabel(L10n.t("words.addWord"))
                }
            }
            .sheet(isPresented: $isAddingWord) {
                WordEditorView(word: nil)
            }
            .sheet(item: $editorWord) { word in
                WordEditorView(word: word)
            }
            .confirmationDialog(L10n.t("words.deleteAllTitle"), isPresented: $showDeleteAllDialog, titleVisibility: .visible) {
                Button(L10n.t("common.deleteAll"), role: .destructive) { library.deleteAllWords() }
                Button(L10n.t("common.cancel"), role: .cancel) { }
            } message: {
                Text(L10n.t("words.deleteAllMessage"))
            }
            .onAppear {
                prepareExport()
            }
            .onChange(of: library.words) { _, _ in
                prepareExport()
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label(favoritesOnly ? L10n.t("words.favEmptyTitle") : L10n.t("words.emptyTitle"),
                  systemImage: favoritesOnly ? "star" : "book.closed")
        } description: {
            Text(favoritesOnly ? L10n.t("words.favEmptySubtitle") : L10n.t("words.emptySubtitle"))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .screenBackground()
    }

    private var wordsList: some View {
        List {
            ForEach(filteredTopics, id: \.self) { topic in
                let items = filteredWords(in: topic)
                if !items.isEmpty {
                    Section {
                        ForEach(items) { word in
                            WordRow(word: word, onEdit: { editorWord = word })
                                .listRowBackground(Theme.card)
                                .swipeActions(edge: .leading) {
                                    Button {
                                        library.toggleFavorite(word.id)
                                    } label: {
                                        Label(word.isFavorite ? L10n.t("words.removeFromFav") : L10n.t("words.addToFav"),
                                              systemImage: word.isFavorite ? "star.slash" : "star")
                                    }
                                    .tint(.yellow)
                                }
                        }
                        .onDelete { offsets in
                            delete(offsets, in: items)
                        }
                    } header: {
                        HStack(spacing: 6) {
                            Text(topic.uppercased())
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Theme.primaryMid)
                            Text("\(items.count)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .listRowSeparatorTint(Theme.border)
        .safeAreaInset(edge: .top, spacing: 0) {
            header
        }
        .searchable(text: $searchText, prompt: L10n.t("words.searchPrompt"))
    }

    // MARK: - Шапка: сводка и чипы тематик

    private var header: some View {
        VStack(spacing: 10) {
            summaryCard
                .padding(.horizontal, 16)
            topicChips
        }
        .padding(.top, 4)
        .padding(.bottom, 2)
        .background(Theme.background)
    }

    private var summaryCard: some View {
        let stats = library.studyStats()
        let toReview = stats.newCount + stats.dueCount
        return HStack(spacing: 0) {
            summaryMetric(value: "\(stats.total)", title: L10n.t("words.summaryTotal"))
            summaryDivider
            summaryMetric(value: "\(toReview)", title: L10n.t("words.summaryReview"))
            summaryDivider
            summaryMetric(value: "\(stats.learnedCount)", title: L10n.t("words.summaryLearned"))
        }
        .padding(.vertical, 16)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var summaryDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.25))
            .frame(width: 1, height: 34)
    }

    private func summaryMetric(value: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var topicChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    selectedTopic = nil
                } label: {
                    ChipLabel(title: L10n.t("study.allTopics"), isOn: selectedTopic == nil)
                }
                .buttonStyle(.plain)

                ForEach(library.topics, id: \.self) { topic in
                    Button {
                        selectedTopic = (selectedTopic == topic) ? nil : topic
                    } label: {
                        ChipLabel(title: topic, isOn: selectedTopic == topic)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Фильтрация

    private var filteredTopics: [String] {
        var topics = Array(Set(sourceWords.map { $0.topic }))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        if let selectedTopic {
            topics = topics.filter { $0 == selectedTopic }
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return topics }
        return topics.filter { topic in
            topic.localizedCaseInsensitiveContains(query) || !filteredWords(in: topic).isEmpty
        }
    }

    private func filteredWords(in topic: String) -> [Word] {
        let items = sourceWords
            .filter { $0.topic == topic }
            .sorted { $0.english.localizedCaseInsensitiveCompare($1.english) == .orderedAscending }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { word in
            word.english.localizedCaseInsensitiveContains(query) ||
            word.definition.localizedCaseInsensitiveContains(query) ||
            word.translation.localizedCaseInsensitiveContains(query) ||
            word.example.localizedCaseInsensitiveContains(query)
        }
    }

    private func prepareExport() {
        exportURL = WordsExporter.writeFile(for: library.words)
    }

    private func delete(_ offsets: IndexSet, in items: [Word]) {
        let ids = Set(offsets.map { items[$0].id })
        library.deleteWords(ids: ids)
    }
}


/// Строка слова: слово, определение (простым английским), перевод и бейдж статуса.
struct WordRow: View {
    @EnvironmentObject private var library: LibraryViewModel
    let word: Word
    var onEdit: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(word.english)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(.primary)
                    if !word.definition.isEmpty {
                        Text(word.definition)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(2)
                    }
                    if !word.translation.isEmpty {
                        Text(word.translation)
                            .font(.footnote)
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .trailing, spacing: 6) {
                Button {
                    library.toggleFavorite(word.id)
                } label: {
                    Image(systemName: word.isFavorite ? "star.fill" : "star")
                        .font(.subheadline)
                        .foregroundStyle(word.isFavorite ? Theme.star : Theme.textTertiary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(word.isFavorite ? L10n.t("words.removeFromFav") : L10n.t("words.addToFav"))
                StatusBadge(status: StudyEngine.status(for: word))
            }
        }
        .padding(.vertical, 4)
    }
}

/// Цветной бейдж статуса изучения слова.
struct StatusBadge: View {
    let status: StudyStatus

    var body: some View {
        Text(status.title)
            .font(.system(size: 10, weight: .bold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(status.color.opacity(0.16))
            .foregroundStyle(status.color)
            .clipShape(Capsule())
            .lineLimit(1)
    }
}

extension StudyStatus {
    var color: Color {
        switch self {
        case .new: return Theme.primaryMid
        case .due: return Theme.warning
        case .reviewing: return Theme.primary
        case .learned: return Theme.success
        }
    }
}

