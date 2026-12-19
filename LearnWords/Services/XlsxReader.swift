import Foundation

enum XlsxError: Error, LocalizedError {
    case noWorksheet

    var errorDescription: String? {
        switch self {
        case .noWorksheet:
            return "В книге Excel не найден ни один лист"
        }
    }
}

/// Чтение первого листа книги Excel (.xlsx) без сторонних библиотек.
/// Формат xlsx — это ZIP-архив с XML-файлами: sharedStrings.xml и worksheets/sheetN.xml.
enum XlsxReader {
    static func readFirstSheetRows(from data: Data) throws -> [[String]] {
        let archive = try ZipReader(data: data)
        let entries = try archive.entries()
        let names = Set(entries.map { $0.name })

        var sharedStrings: [String] = []
        if names.contains("xl/sharedStrings.xml"),
           let sharedData = try archive.readEntry(named: "xl/sharedStrings.xml") {
            sharedStrings = SharedStringsParser.parse(sharedData)
        }

        let sheetPath = try resolveSheetPath(archive: archive, names: names, entries: entries)
        guard let sheetData = try archive.readEntry(named: sheetPath) else {
            throw XlsxError.noWorksheet
        }
        return SheetParser.parse(sheetData, sharedStrings: sharedStrings)
    }

    private static func resolveSheetPath(archive: ZipReader, names: Set<String>, entries: [ZipEntry]) throws -> String {
        var sheets: [(name: String, relID: String)] = []
        var relTargets: [String: String] = [:]

        if names.contains("xl/workbook.xml"),
           let workbookData = try archive.readEntry(named: "xl/workbook.xml") {
            sheets = WorkbookParser.parse(workbookData)
        }
        if names.contains("xl/_rels/workbook.xml.rels"),
           let relsData = try archive.readEntry(named: "xl/_rels/workbook.xml.rels") {
            relTargets = RelationshipsParser.parse(relsData)
        }

        // Предпочитаем лист с названием "Words", иначе первый лист из книги.
        let preferred = sheets.first(where: { $0.name.lowercased() == "words" }) ?? sheets.first
        if let preferred, let target = relTargets[preferred.relID] {
            let normalized = normalizeTarget(target)
            if names.contains(normalized) { return normalized }
        }
        if names.contains("xl/worksheets/sheet1.xml") {
            return "xl/worksheets/sheet1.xml"
        }
        let worksheetNames = entries
            .map { $0.name }
            .filter { $0.hasPrefix("xl/worksheets/") && $0.hasSuffix(".xml") && !$0.contains("_rels") }
            .sorted()
        if let first = worksheetNames.first {
            return first
        }
        throw XlsxError.noWorksheet
    }

    private static func normalizeTarget(_ target: String) -> String {
        if target.hasPrefix("/") {
            return String(target.dropFirst())
        }
        return "xl/" + target
    }
}

// MARK: - Разбор sharedStrings.xml

private final class SharedStringsParser: NSObject, XMLParserDelegate {
    private(set) var strings: [String] = []
    private var current = ""
    private var insideItem = false
    private var insideText = false

    static func parse(_ data: Data) -> [String] {
        let delegate = SharedStringsParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.strings
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        switch elementName {
        case "si":
            insideItem = true
            current = ""
        case "t":
            if insideItem { insideText = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if insideText { current += string }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        switch elementName {
        case "t":
            insideText = false
        case "si":
            insideItem = false
            strings.append(current)
            current = ""
        default:
            break
        }
    }
}

// MARK: - Разбор листа

private final class SheetParser: NSObject, XMLParserDelegate {
    private let sharedStrings: [String]
    private(set) var rows: [[String]] = []
    private var currentRow: [String] = []
    private var currentColumn = 0
    private var cellType = ""
    private var cellValue = ""
    private var inlineText = ""
    private var insideValue = false
    private var insideInlineText = false

    init(sharedStrings: [String]) {
        self.sharedStrings = sharedStrings
        super.init()
    }

    static func parse(_ data: Data, sharedStrings: [String]) -> [[String]] {
        let delegate = SheetParser(sharedStrings: sharedStrings)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.rows
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        switch elementName {
        case "row":
            currentRow = []
        case "c":
            cellType = attributeDict["t"] ?? ""
            cellValue = ""
            inlineText = ""
            if let ref = attributeDict["r"], let column = SheetParser.columnIndex(from: ref) {
                currentColumn = column
            } else {
                currentColumn = currentRow.count
            }
        case "v":
            insideValue = true
        case "t":
            if cellType == "inlineStr" { insideInlineText = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if insideValue {
            cellValue += string
        } else if insideInlineText {
            inlineText += string
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        switch elementName {
        case "v":
            insideValue = false
        case "t":
            insideInlineText = false
        case "c":
            var value = ""
            if cellType == "inlineStr" {
                value = inlineText
            } else if cellType == "s" {
                let trimmed = cellValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if let index = Int(trimmed), index >= 0, index < sharedStrings.count {
                    value = sharedStrings[index]
                }
            } else {
                value = cellValue
            }
            setCell(value, at: currentColumn)
        case "row":
            rows.append(currentRow)
            currentRow = []
        default:
            break
        }
    }

    private func setCell(_ value: String, at column: Int) {
        guard column >= 0 else { return }
        if column < currentRow.count {
            currentRow[column] = value
        } else {
            while currentRow.count < column {
                currentRow.append("")
            }
            currentRow.append(value)
        }
    }

    /// "A1" -> 0, "B1" -> 1, "AA1" -> 26
    static func columnIndex(from reference: String) -> Int? {
        var result = 0
        var found = false
        for ch in reference.uppercased() {
            guard let ascii = ch.asciiValue, ascii >= 65, ascii <= 90 else { break }
            result = result * 26 + Int(ascii - 64)
            found = true
        }
        return found ? result - 1 : nil
    }
}

// MARK: - Разбор workbook.xml и связей

private final class WorkbookParser: NSObject, XMLParserDelegate {
    private(set) var sheets: [(name: String, relID: String)] = []

    static func parse(_ data: Data) -> [(name: String, relID: String)] {
        let delegate = WorkbookParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.sheets
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        guard elementName == "sheet" else { return }
        let name = attributeDict["name"] ?? ""
        let relID = attributeDict["r:id"] ?? attributeDict["id"] ?? ""
        sheets.append((name: name, relID: relID))
    }
}

private final class RelationshipsParser: NSObject, XMLParserDelegate {
    private(set) var targets: [String: String] = [:]

    static func parse(_ data: Data) -> [String: String] {
        let delegate = RelationshipsParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.targets
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        guard elementName == "Relationship" else { return }
        if let id = attributeDict["Id"], let target = attributeDict["Target"] {
            targets[id] = target
        }
    }
}
