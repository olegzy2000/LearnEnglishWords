import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @EnvironmentObject private var library: LibraryViewModel

    @State private var isFileImporterPresented = false
    @State private var isImporting = false
    @State private var parsed: ParsedImport?
    @State private var fileName = ""
    @State private var errorMessage: String?
    @State private var resultMessage: String?
    @State private var updateExisting = true
    @State private var templateURL: URL?

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.commaSeparatedText, .tabSeparatedText, .plainText, .text]
        if let xlsx = UTType(filenameExtension: "xlsx") {
            types.insert(xlsx, at: 0)
        }
        return types
    }

    var body: some View {
        NavigationStack {
            Form {
                formatSection
                importSection

                if isImporting {
                    Section {
                        ProgressView(L10n.t("import.reading"))
                    }
                }

                if let parsed {
                    resultSection(parsed)
                    previewSection(parsed)
                }
            }
            .brandFormBackground()
            .tint(Theme.primary)
            .navigationTitle(L10n.t("import.title"))
            .fileImporter(isPresented: $isFileImporterPresented, allowedContentTypes: allowedTypes) { result in
                handleFileSelection(result)
            }
            .alert(L10n.t("import.errorTitle"), isPresented: errorBinding) {
                Button(L10n.t("common.ok"), role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .alert(L10n.t("import.doneTitle"), isPresented: resultBinding) {
                Button(L10n.t("common.ok"), role: .cancel) { resultMessage = nil }
            } message: {
                Text(resultMessage ?? "")
            }
            .onAppear {
                prepareTemplate()
            }
        }
    }

    // MARK: - Секции

    private var formatSection: some View {
        Section {
            Text(L10n.t("import.formatFile"))
            Text(L10n.t("import.formatColumns"))
                .font(.footnote.monospaced())
            Text(L10n.t("import.formatHint"))
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text(L10n.t("import.formatHeader"))
        }
    }

    private var importSection: some View {
        Section {
            Button {
                isFileImporterPresented = true
            } label: {
                Label(L10n.t("import.chooseFile"), systemImage: "folder")
            }
            if let templateURL {
                ShareLink(item: templateURL) {
                    Label(L10n.t("import.sendTemplate"), systemImage: "square.and.arrow.up")
                }
            }
        } header: {
            Text(L10n.t("import.sectionHeader"))
        } footer: {
            Text(L10n.t("import.footer"))
        }
    }

    private func resultSection(_ parsed: ParsedImport) -> some View {
        Section {
            LabeledContent(L10n.t("import.file"), value: fileName)
            LabeledContent(L10n.t("import.wordsToImport"), value: "\(parsed.rows.count)")
            if !parsed.skippedLines.isEmpty {
                LabeledContent(L10n.t("import.skippedRows"), value: "\(parsed.skippedLines.count)")
            }
            Toggle(L10n.t("import.updateExisting"), isOn: $updateExisting)
            Button {
                performImport(parsed)
            } label: {
                Label(L10n.f("import.importButton", parsed.rows.count), systemImage: "arrow.down.doc")
                    .font(.headline)
            }
        } header: {
            Text(L10n.t("import.resultHeader"))
        }
    }

    @ViewBuilder
    private func previewSection(_ parsed: ParsedImport) -> some View {
        if !parsed.rows.isEmpty {
            Section(L10n.t("import.previewHeader")) {
                ForEach(Array(parsed.rows.prefix(50))) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.english)
                            .font(.subheadline.weight(.semibold))
                        if !row.definition.isEmpty {
                            Text(row.definition)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        if !row.translation.isEmpty {
                            Text(row.translation)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Text(row.topic)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                if parsed.rows.count > 50 {
                    Text(L10n.f("import.more", parsed.rows.count - 50))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Привязки и действия

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private var resultBinding: Binding<Bool> {
        Binding(
            get: { resultMessage != nil },
            set: { if !$0 { resultMessage = nil } }
        )
    }

    private func handleFileSelection(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            load(url: url)
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private func load(url: URL) {
        isImporting = true
        parsed = nil
        fileName = url.lastPathComponent
        Task { @MainActor in
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let fileExtension = url.pathExtension
                let parsedImport = try await Task.detached(priority: .userInitiated) { () async throws -> ParsedImport in
                    let data = try Data(contentsOf: url)
                    return try SpreadsheetImporter.parse(data: data, fileExtension: fileExtension)
                }.value
                parsed = parsedImport
            } catch {
                errorMessage = error.localizedDescription
            }
            isImporting = false
        }
    }

    private func performImport(_ parsed: ParsedImport) {
        let result = library.importRows(parsed.rows, updateExisting: updateExisting)
        var parts: [String] = [
            L10n.f("import.added", result.added),
            L10n.f("import.updated", result.updated),
            L10n.f("import.skippedSummary", result.skipped),
        ]
        if !parsed.skippedLines.isEmpty {
            parts.append(L10n.f("import.errorRows", parsed.skippedLines.count))
        }
        resultMessage = parts.joined(separator: "\n")
        self.parsed = nil
    }

    private func prepareTemplate() {
        guard templateURL == nil else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("learnwords_template.csv")
        do {
            try CSVTemplate.contents.write(to: url, atomically: true, encoding: .utf8)
            templateURL = url
        } catch {
            templateURL = nil
        }
    }
}
