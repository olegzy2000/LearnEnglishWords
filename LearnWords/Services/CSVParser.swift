import Foundation
import CoreFoundation

/// Разбор CSV/TSV: кавычки, экранированные кавычки, переводы строк,
/// автоопределение разделителя (Excel в русской локали сохраняет `;`),
/// автоопределение кодировки (UTF-8 или Windows-1251).
enum CSVParser {
    static func parse(data: Data, preferredDelimiter: Character? = nil) -> [[String]] {
        let text = decodeText(data)
        let delimiter = preferredDelimiter ?? detectDelimiter(in: text)
        return parseText(text, delimiter: delimiter)
    }

    static func decodeText(_ data: Data) -> String {
        if let utf8 = String(data: data, encoding: .utf8) {
            return stripBOM(utf8)
        }
        let windowsCyrillic = String.Encoding(
            rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.windowsCyrillic.rawValue))
        )
        if let cp1251 = String(data: data, encoding: windowsCyrillic) {
            return cp1251
        }
        if let latin = String(data: data, encoding: .isoLatin1) {
            return latin
        }
        return ""
    }

    static func detectDelimiter(in text: String) -> Character {
        let firstLine = text.split(whereSeparator: { $0 == "\n" || $0 == "\r" }).first.map(String.init) ?? text
        let candidates: [Character] = [",", ";", "\t"]
        var best: Character = ","
        var bestCount = 0
        for candidate in candidates {
            let count = countUnquoted(firstLine, character: candidate)
            if count > bestCount {
                bestCount = count
                best = candidate
            }
        }
        return best
    }

    private static func countUnquoted(_ line: String, character: Character) -> Int {
        var count = 0
        var inQuotes = false
        for ch in line {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == character && !inQuotes {
                count += 1
            }
        }
        return count
    }

    static func parseText(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" {
                        field.append("\"")
                        i += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                if ch == "\"" && field.isEmpty {
                    inQuotes = true
                } else if ch == delimiter {
                    row.append(field)
                    field = ""
                } else if ch == "\n" {
                    row.append(field)
                    field = ""
                    rows.append(row)
                    row = []
                } else if ch == "\r" {
                    row.append(field)
                    field = ""
                    rows.append(row)
                    row = []
                    if i + 1 < chars.count && chars[i + 1] == "\n" {
                        i += 1
                    }
                } else {
                    field.append(ch)
                }
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }

    static func stripBOM(_ text: String) -> String {
        if text.hasPrefix("\u{FEFF}") {
            return String(text.dropFirst())
        }
        return text
    }
}

/// Содержимое шаблона CSV, который приложение предлагает заполнить в Excel.
/// Колонки: Тематика, Английское слово, Definition (простыми словами), Перевод (необязательно),
/// Пример, Перевод примера. В определениях не используем запятые, чтобы не усложнять шаблон.
enum CSVTemplate {
    static let contents: String = {
        let rows: [String] = [
            "Тематика,Английское слово,Definition,Перевод,Пример,Перевод примера",
            "Еда,breakfast,the first meal of the day,завтрак,I have breakfast at 8 am.,Я завтракаю в 8 утра.",
            "Еда,to order,to ask for food or a drink in a cafe,заказывать,We ordered two coffees.,Мы заказали два кофе.",
            "Путешествия,flight,a journey in an airplane,рейс,Our flight is delayed.,Наш рейс задержан.",
            "Путешествия,luggage,bags you take with you when you travel,багаж,Where is the luggage?,Где находится багаж?",
            "Работа,deadline,the last time when work must be finished,срок сдачи,The deadline is Friday.,Срок сдачи — пятница.",
            "Работа,meeting,a time when people come together to talk,встреча,The meeting starts at 10.,Встреча начинается в 10.",
            "Общая,serendipity,a lucky thing that happens by chance,счастливая случайность,Finding this cafe was pure serendipity.,Найти это кафе было чистой случайностью.",
        ]
        return "\u{FEFF}" + rows.joined(separator: "\r\n") + "\r\n"
    }()
}
