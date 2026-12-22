import Foundation

/// Внешние подсказки для редактора слова:
/// - автодополнение английских слов и фраз — Datamuse (`api.datamuse.com/sug`);
/// - определение и пример — бесплатный словарь `dictionaryapi.dev`;
/// - перевод на русский — Google Translate (публичный endpoint, без ключа).
///
/// Все запросы идут по HTTPS без ключей и без сторонних библиотек.
/// Любая сетевая ошибка — это просто отсутствие подсказок: ошибки не показываем.
enum WordLookupService {

    /// Вариант автодополнения английского слова.
    struct Suggestion: Identifiable, Hashable {
        let word: String

        var id: String { word }
    }

    /// Предложение автозаполнения: что можно подставить в пустые поля редактора.
    struct LookupResult: Equatable {
        var definition: String = ""
        var example: String = ""
        var translation: String = ""
        var exampleTranslation: String = ""

        var isEmpty: Bool {
            definition.isEmpty && example.isEmpty && translation.isEmpty && exampleTranslation.isEmpty
        }
    }

    /// Полный набор подсказок для введённого слова: автодополнение + автозаполнение.
    struct LookupResponse: Equatable {
        var suggestions: [Suggestion] = []
        var result = LookupResult()
    }

    /// Запускает все запросы параллельно и собирает ответ.
    static func lookup(for text: String) async -> LookupResponse {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return LookupResponse() }
        async let suggestions = suggest(prefix: query)
        async let meaning = definition(for: query)
        async let translation = translateToRussian(query)
        let (foundSuggestions, foundMeaning, foundTranslation) = await (suggestions, meaning, translation)
        var response = LookupResponse()
        response.suggestions = foundSuggestions
        response.result.definition = foundMeaning.definition
        response.result.example = foundMeaning.example
        response.result.translation = foundTranslation
        if !foundMeaning.example.isEmpty {
            response.result.exampleTranslation = await translateToRussian(foundMeaning.example)
        }
        return response
    }

    /// Автодополнение английских слов и фраз по началу ввода (до 8 вариантов).
    static func suggest(prefix: String) async -> [Suggestion] {
        let query = prefix.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return [] }
        var components = URLComponents(string: "https://api.datamuse.com/sug")
        components?.queryItems = [
            URLQueryItem(name: "s", value: query),
            URLQueryItem(name: "max", value: "8"),
        ]
        guard let url = components?.url,
              let data = await fetch(url),
              let items = try? JSONDecoder().decode([DatamuseSuggestion].self, from: data) else {
            return []
        }
        return items.map { Suggestion(word: $0.word) }
    }

    /// Определение на английском и пример употребления (dictionaryapi.dev).
    static func definition(for word: String) async -> (definition: String, example: String) {
        let clean = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty,
              let encoded = clean.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)"),
              let data = await fetch(url),
              let entries = try? JSONDecoder().decode([DictionaryEntry].self, from: data) else {
            return ("", "")
        }
        // Берём первое определение; пример ищем по всем значениям — в словаре он есть
        // не у каждого определения.
        var firstDefinition = ""
        var firstExample = ""
        for entry in entries {
            for meaning in entry.meanings {
                for item in meaning.definitions {
                    if firstDefinition.isEmpty, !item.definition.isEmpty {
                        firstDefinition = item.definition
                    }
                    if firstExample.isEmpty, let example = item.example, !example.isEmpty {
                        firstExample = example
                    }
                    if !firstDefinition.isEmpty && !firstExample.isEmpty {
                        return (firstDefinition, firstExample)
                    }
                }
            }
        }
        return (firstDefinition, firstExample)
    }

    /// Перевод английского текста на русский через Google Translate.
    /// Endpoint публичный и неофициальный: при недоступности вернётся пустая строка.
    static func translateToRussian(_ text: String) async -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return "" }
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "en"),
            URLQueryItem(name: "tl", value: "ru"),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: clean),
        ]
        guard let url = components?.url,
              let data = await fetch(url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let chunks = json.first as? [Any] else {
            return ""
        }
        let translated = chunks.compactMap { chunk -> String? in
            guard let pair = chunk as? [Any], let piece = pair.first as? String else { return nil }
            return piece
        }
        return translated.joined().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Сеть и разбор ответов

    /// GET-запрос с таймаутом; при любой ошибке возвращает nil.
    private static func fetch(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 6
        request.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            return nil
        }
        return data
    }

    private struct DatamuseSuggestion: Decodable {
        let word: String
    }

    private struct DictionaryEntry: Decodable {
        let meanings: [Meaning]

        struct Meaning: Decodable {
            let definitions: [Definition]
        }

        struct Definition: Decodable {
            let definition: String
            let example: String?
        }
    }
}
