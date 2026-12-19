import Foundation

/// Экспорт всех слов в CSV, совместимый с импортом приложения и Excel.
/// Колонки те же, что у шаблона: Тематика, Английское слово, Definition,
/// Перевод, Пример, Перевод примера.
enum WordsExporter {
    static let headers = ["Тематика", "Английское слово", "Definition", "Перевод", "Пример", "Перевод примера"]

    /// Постоянное имя файла, чтобы ShareLink не плодил копии.
    static let fileName = "learnwords_words.csv"

    /// CSV-содержимое всех слов: UTF-8 BOM, CRLF и экранирование по RFC 4180.
    /// Порядок строк — по тематике, затем по слову (как в списке «Слова»).
    static func csv(for words: [Word]) -> String {
        let sorted = words.sorted { lhs, rhs in
            let byTopic = lhs.topic.localizedCaseInsensitiveCompare(rhs.topic)
            if byTopic != .orderedSame { return byTopic == .orderedAscending }
            return lhs.english.localizedCaseInsensitiveCompare(rhs.english) == .orderedAscending
        }
        var lines: [String] = [headers.map(escape).joined(separator: ",")]
        for word in sorted {
            let fields = [word.topic, word.english, word.definition, word.translation, word.example, word.exampleTranslation]
            lines.append(fields.map(escape).joined(separator: ","))
        }
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Пишет CSV во временную папку и возвращает URL файла (nil при ошибке записи).
    static func writeFile(for words: [Word]) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try csv(for: words).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    /// Поле CSV: оборачиваем в кавычки, если внутри есть запятая, кавычка или перевод строки.
    static func escape(_ field: String) -> String {
        let needsQuotes = field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r")
        guard needsQuotes else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
