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
                        ProgressView("Читаю файл…")
                    }
                }

                if let parsed {
                    resultSection(parsed)
                    previewSection(parsed)
                }
            }
            .navigationTitle("Импорт")
            .fileImporter(isPresented: $isFileImporterPresented, allowedContentTypes: allowedTypes) { result in
                handleFileSelection(result)
            }
            .alert("Ошибка импорта", isPresented: errorBinding) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("Готово", isPresented: resultBinding) {
                Button("OK", role: .cancel) { resultMessage = nil }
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
            Text("Файл Excel (.xlsx) или CSV/TSV. Первая строка — заголовки столбцов:")
            Text("Тематика | Английское слово | Перевод | Пример | Перевод примера")
                .font(.footnote.monospaced())
            Text("Обязательны только «Английское слово» и «Перевод». Заголовки можно писать и по-английски: Topic, Word, Translation, Example, ExampleTranslation. Если в книге несколько листов, берётся лист «Words» или первый лист.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text("Формат файла")
        }
    }

    private var importSection: some View {
        Section {
            Button {
                isFileImporterPresented = true
            } label: {
                Label("Выбрать файл…", systemImage: "folder")
            }
            if let templateURL {
                ShareLink(item: templateURL) {
                    Label("Отправить шаблон CSV", systemImage: "square.and.arrow.up")
                }
            }
        } header: {
            Text("Импорт из файла")
        } footer: {
            Text("Шаблон CSV можно открыть в Excel, Numbers или Google Таблицах, заполнить и сохранить как .xlsx или .csv.")
        }
    }

    private func resultSection(_ parsed: ParsedImport) -> some View {
        Section {
            LabeledContent("Файл", value: fileName)
            LabeledContent("Слов к импорту", value: "\(parsed.rows.count)")
            if !parsed.skippedLines.isEmpty {
                LabeledContent("Пропущено строк", value: "\(parsed.skippedLines.count)")
            }
            Toggle("Обновлять существующие слова", isOn: $updateExisting)
            Button {
                performImport(parsed)
            } label: {
                Label("Импортировать \(parsed.rows.count) слов", systemImage: "arrow.down.doc")
                    .font(.headline)
            }
        } header: {
            Text("Результат разбора")
        }
    }

    @ViewBuilder
    private func previewSection(_ parsed: ParsedImport) -> some View {
        if !parsed.rows.isEmpty {
            Section("Предпросмотр") {
                ForEach(Array(parsed.rows.prefix(50))) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.english)
                            .font(.subheadline.weight(.semibold))
                        Text(row.translation)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Text(row.topic)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                if parsed.rows.count > 50 {
                    Text("… и ещё \(parsed.rows.count - 50)")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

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

    // MARK: - Действия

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
            "Добавлено: \(result.added)",
            "Обновлено: \(result.updated)",
            "Пропущено: \(result.skipped)",
        ]
        if !parsed.skippedLines.isEmpty {
            parts.append("Строк с ошибками: \(parsed.skippedLines.count)")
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
