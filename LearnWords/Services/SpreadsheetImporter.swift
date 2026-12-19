import Foundation

enum ImportError: Error, LocalizedError, Equatable {
    case unsupportedFile
    case emptyFile
    case headerNotFound
    case noWordsFound

    var errorDescription: String? {
        switch self {
        case .unsupportedFile:
            return L10n.t("err.unsupported")
        case .emptyFile:
            return L10n.t("err.empty")
        case .headerNotFound:
            return L10n.t("err.headerNotFound")
        case .noWordsFound:
            return L10n.t("err.noWords")
        }
    }
}

enum ImportColumn: CaseIterable {
    case topic
    case english
    case definition
    case translation
    case example
    case exampleTranslation
}

/// Превращает содержимое .xlsx / .csv / .tsv в список слов по согласованному формату.
enum SpreadsheetImporter {
    /// Согласованный формат: первая строка — заголовки
    /// «Тематика | Английское слово | Перевод | Пример | Перевод примера»
    /// (допускаются английские варианты Topic | Word | Translation | Example | ExampleTranslation).
    static func parse(data: Data, fileExtension: String) throws -> ParsedImport {
        guard !data.isEmpty else { throw ImportError.emptyFile }
        let ext = fileExtension.lowercased()
        let table: [[String]]
        if ext == "xlsx" || isZipArchive(data) {
            table = try XlsxReader.readFirstSheetRows(from: data)
        } else if ext == "csv" || ext == "tsv" || ext == "txt" {
            table = CSVParser.parse(data: data, preferredDelimiter: ext == "tsv" ? "\t" : nil)
        } else {
            throw ImportError.unsupportedFile
        }
        return try buildRows(from: table)
    }

    static func isZipArchive(_ data: Data) -> Bool {
        guard data.count >= 2 else { return false }
        let bytes = [UInt8](data.prefix(2))
        return bytes[0] == 0x50 && bytes[1] == 0x4B
    }

    // MARK: - Разбор таблицы

    static func buildRows(from table: [[String]]) throws -> ParsedImport {
        let searchLimit = min(table.count, 5)
        var headerRowIndex: Int?
        var mapping: [ImportColumn: Int] = [:]

        if searchLimit > 0 {
            for index in 0..<searchLimit {
                let candidate = columnMapping(for: table[index])
                let hasEnglish = candidate[.english] != nil
                let hasAnswer = candidate[.definition] != nil || candidate[.translation] != nil
                if hasEnglish && hasAnswer {
                    headerRowIndex = index
                    mapping = candidate
                    break
                }
            }
        }

        guard let headerRowIndex,
              let englishIndex = mapping[.english] else {
            throw ImportError.headerNotFound
        }

        let definitionIndex = mapping[.definition]
        let translationIndex = mapping[.translation]
        let topicIndex = mapping[.topic]
        let exampleIndex = mapping[.example]
        let exampleTranslationIndex = mapping[.exampleTranslation]

        var rows: [ImportedWordRow] = []
        var skipped: [Int] = []
        var seenKeys = Set<String>()

        let firstDataRow = headerRowIndex + 1
        if firstDataRow < table.count {
            for rowIndex in firstDataRow..<table.count {
                let row = table[rowIndex]
                let lineNumber = rowIndex + 1
                let isBlank = row.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                if isBlank { continue }

                let english = value(row, at: englishIndex)
                let definition = value(row, at: definitionIndex)
                let translation = value(row, at: translationIndex)
                // Обязательны слово и хотя бы одно из: определение или перевод.
                if english.isEmpty || (definition.isEmpty && translation.isEmpty) {
                    skipped.append(lineNumber)
                    continue
                }

                let rawTopic = value(row, at: topicIndex)
                let topic = rawTopic.isEmpty ? L10n.defaultTopic : rawTopic
                let key = WordStore.matchKey(topic: topic, english: english)
                if seenKeys.contains(key) {
                    skipped.append(lineNumber)
                    continue
                }
                seenKeys.insert(key)

                rows.append(ImportedWordRow(
                    topic: topic,
                    english: english,
                    definition: definition,
                    translation: translation,
                    example: value(row, at: exampleIndex),
                    exampleTranslation: value(row, at: exampleTranslationIndex),
                    line: lineNumber
                ))
            }
        }

        guard !rows.isEmpty else { throw ImportError.noWordsFound }
        return ParsedImport(rows: rows, skippedLines: skipped)
    }

    private static func value(_ row: [String], at index: Int?) -> String {
        guard let index, index >= 0, index < row.count else { return "" }
        return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Распознавание заголовков

    private static let synonyms: [(column: ImportColumn, names: [String])] = [
        (.exampleTranslation, ["exampletranslation", "переводпримера", "translationexample", "переводпредложения"]),
        (.topic, ["topic", "тема", "тематика", "категория", "category", "theme"]),
        (.definition, ["definition", "englishdefinition", "определение", "описание", "determination", "explanation", "description", "простоеопределение"]),
        (.english, ["english", "word", "слово", "английскоеслово", "englishword", "phrase", "фраза"]),
        (.example, ["example", "пример", "examplesentence", "примерпредложения", "предложение", "sentence"]),
        (.translation, ["translation", "перевод", "russian", "русскийперевод", "meaning", "значение"]),
    ]

    private static func columnMapping(for headerRow: [String]) -> [ImportColumn: Int] {
        var mapping: [ImportColumn: Int] = [:]
        for (index, rawHeader) in headerRow.enumerated() {
            let normalized = normalize(rawHeader)
            guard !normalized.isEmpty else { continue }
            guard let column = column(forNormalizedHeader: normalized) else { continue }
            if mapping[column] == nil {
                mapping[column] = index
            }
        }
        return mapping
    }

    private static func column(forNormalizedHeader normalized: String) -> ImportColumn? {
        for item in synonyms where item.names.contains(normalized) {
            return item.column
        }
        // Нечёткое совпадение: заголовок содержит ключевое слово.
        let fuzzy: [(ImportColumn, [String])] = [
            (.exampleTranslation, ["переводпримера", "exampletranslation"]),
            (.topic, ["темат", "topic", "категор", "category", "theme"]),
            (.definition, ["определен", "описан", "definition", "descript", "explan"]),
            (.example, ["пример", "example"]),
            (.translation, ["перевод", "translation", "meaning", "значен"]),
            (.english, ["англ", "english", "слово", "word", "phrase", "фраз"]),
        ]
        for (column, keys) in fuzzy where keys.contains(where: { normalized.contains($0) }) {
            return column
        }
        return nil
    }

    /// Нижний регистр, без пробелов и знаков — чтобы «Example Translation» и «example_translation» совпадали.
    static func normalize(_ text: String) -> String {
        let lowered = text.lowercased()
        let separators = CharacterSet.whitespacesAndNewlines
            .union(CharacterSet(charactersIn: "_-./\\:;()[]{},№\"'«»"))
        return lowered.components(separatedBy: separators).joined()
    }
}
