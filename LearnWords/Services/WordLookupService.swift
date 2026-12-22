import Foundation

/// Внешние подсказки для редактора слова:
/// - определение — бесплатный словарь `dictionaryapi.dev`;
/// - перевод на русский — Google Translate, а если он недоступен, запасной MyMemory.
///
/// Все запросы идут по HTTPS без ключей и без сторонних библиотек.
/// Любая сетевая ошибка — это просто отсутствие подсказки: ошибки не показываем.
enum WordLookupService {

    /// Что можно подставить в пустые поля редактора.
    struct LookupResult: Equatable {
        var definition: String = ""
        var translation: String = ""

        var isEmpty: Bool {
            definition.isEmpty && translation.isEmpty
        }
    }

    /// Запускает запросы параллельно: определение и перевод.
    static func lookup(for text: String) async -> LookupResult {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return LookupResult() }
        async let meaning = definition(for: query)
        async let translated = translateToRussian(query)
        var result = LookupResult()
        result.definition = await meaning
        result.translation = await translated
        return result
    }

    /// Определение на английском (dictionaryapi.dev). Пустая строка, если слова нет.
    static func definition(for word: String) async -> String {
        let clean = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)"),
              let data = await fetch(url),
              let entries = try? JSONDecoder().decode([DictionaryEntry].self, from: data) else {
            return ""
        }
        for entry in entries {
            for meaning in entry.meanings {
                for item in meaning.definitions where !item.definition.isEmpty {
                    return item.definition
                }
            }
        }
        return ""
    }

    /// Перевод английского текста на русский: сначала Google Translate,
    /// затем запасной сервер MyMemory.
    static func translateToRussian(_ text: String) async -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        if let google = await googleTranslate(clean) { return google }
        if let memory = await myMemoryTranslate(clean) { return memory }
        return ""
    }

    // MARK: - Переводчики

    /// Google Translate для словаря Chrome (`clients5.google.com`): отдаёт `["яблоко"]`.
    /// Этот endpoint отвечает, даже когда `translate.googleapis.com` возвращает 429.
    private static func googleTranslate(_ text: String) async -> String? {
        var components = URLComponents(string: "https://clients5.google.com/translate_a/t")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "dict-chrome-ex"),
            URLQueryItem(name: "sl", value: "en"),
            URLQueryItem(name: "tl", value: "ru"),
            URLQueryItem(name: "q", value: text),
        ]
        guard let url = components?.url,
              let data = await fetch(url),
              let json = try? JSONSerialization.jsonObject(with: data) else { return nil }
        let translated = strings(from: json).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        return translated.isEmpty ? nil : translated
    }

    /// Запасной переводчик — MyMemory (`api.mymemory.translated.net`).
    private static func myMemoryTranslate(_ text: String) async -> String? {
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")
        components?.queryItems = [
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "langpair", value: "en|ru"),
        ]
        guard let url = components?.url,
              let data = await fetch(url),
              let response = try? JSONDecoder().decode(MyMemoryResponse.self, from: data) else {
            return nil
        }
        // При превышении лимита сервис присылает предупреждение вместо перевода.
        let translated = response.responseData.translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !translated.isEmpty,
              !translated.uppercased().contains("MYMEMORY WARNING"),
              !translated.uppercased().contains("QUERY LENGTH LIMIT") else { return nil }
        return translated
    }

    /// Достаёт строки из ответа JSON любой вложенности (Google отдаёт строку или массив строк).
    private static func strings(from value: Any) -> [String] {
        if let text = value as? String { return [text] }
        if let array = value as? [Any] { return array.flatMap { strings(from: $0) } }
        return []
    }

    // MARK: - Сеть и разбор ответов

    /// GET-запрос с таймаутом; при любой ошибке возвращает nil.
    private static func fetch(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            return nil
        }
        return data
    }

    private struct DictionaryEntry: Decodable {
        let meanings: [Meaning]

        struct Meaning: Decodable {
            let definitions: [Definition]
        }

        struct Definition: Decodable {
            let definition: String
        }
    }

    private struct MyMemoryResponse: Decodable {
        struct ResponseData: Decodable {
            let translatedText: String
        }

        let responseData: ResponseData
    }
}
