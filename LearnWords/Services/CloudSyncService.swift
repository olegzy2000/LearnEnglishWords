import Foundation

/// Настройки облачной синхронизации (хранятся только на устройстве).
struct CloudSyncConfig: Codable, Equatable {
    var repository: String = ""
    var branch: String = "main"
    var path: String = "LearnWordsSync/words_sync.json"
    var token: String = ""

    static let storageKey = "learnwords.cloud.config.v1"

    static func load() -> CloudSyncConfig {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let config = try? JSONDecoder().decode(CloudSyncConfig.self, from: data) else {
            return CloudSyncConfig()
        }
        return config
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: CloudSyncConfig.storageKey)
    }

    /// Принимает "логин/репозиторий", "https://github.com/логин/репозиторий(.git)" и т.п.
    var normalizedRepository: String {
        var value = repository.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = value.range(of: "github.com/") {
            value = String(value[range.upperBound...])
        }
        while value.hasSuffix("/") { value.removeLast() }
        if value.hasSuffix(".git") { value.removeLast(4) }
        return value
    }

    var normalizedPath: String {
        path.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

enum CloudSyncError: Error, LocalizedError {
    case notConfigured
    case encodingFailed
    case invalidResponse
    case server(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Заполните репозиторий, ветку, путь и токен GitHub."
        case .encodingFailed:
            return "Не удалось подготовить данные для выгрузки."
        case .invalidResponse:
            return "GitHub вернул неожиданный ответ."
        case .server(let status, let message):
            if message.isEmpty {
                return "GitHub API: ошибка \(status)."
            }
            return "GitHub API: ошибка \(status). \(message)"
        }
    }
}

/// Выгрузка снимка слов и настроек в репозиторий GitHub через Contents API.
/// Виджет затем скачивает этот файл по raw-ссылке из AppConfig.cloudSyncURLString.
enum CloudSyncService {
    static func upload(snapshot: SyncSnapshot, config: CloudSyncConfig) async throws {
        let repo = config.normalizedRepository
        let branch = config.branch.trimmingCharacters(in: .whitespacesAndNewlines)
        let path = config.normalizedPath
        let token = config.token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !repo.isEmpty, repo.contains("/"), !branch.isEmpty, !path.isEmpty, !token.isEmpty else {
            throw CloudSyncError.notConfigured
        }
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/contents/\(path)") else {
            throw CloudSyncError.invalidResponse
        }
        guard let snapshotData = try? JSONEncoder().encode(snapshot) else {
            throw CloudSyncError.encodingFailed
        }
        let content = snapshotData.base64EncodedString()

        // 1. Проверяем, существует ли файл, чтобы получить sha для обновления.
        var existingSHA: String?
        var getRequest = URLRequest(url: url)
        getRequest.httpMethod = "GET"
        applyHeaders(&getRequest, token: token)
        let (getData, getResponse) = try await URLSession.shared.data(for: getRequest)
        if let http = getResponse as? HTTPURLResponse {
            if http.statusCode == 200 {
                if let json = try? JSONSerialization.jsonObject(with: getData) as? [String: Any],
                   let sha = json["sha"] as? String {
                    existingSHA = sha
                }
            } else if http.statusCode != 404 {
                throw CloudSyncError.server(status: http.statusCode, message: message(from: getData))
            }
        }

        // 2. Создаём или обновляем файл.
        var body: [String: Any] = [
            "message": "Sync words from LearnWords app",
            "content": content,
            "branch": branch,
        ]
        if let existingSHA {
            body["sha"] = existingSHA
        }
        var putRequest = URLRequest(url: url)
        putRequest.httpMethod = "PUT"
        putRequest.httpBody = try JSONSerialization.data(withJSONObject: body)
        applyHeaders(&putRequest, token: token)
        let (putData, putResponse) = try await URLSession.shared.data(for: putRequest)
        guard let http = putResponse as? HTTPURLResponse else {
            throw CloudSyncError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw CloudSyncError.server(status: http.statusCode, message: message(from: putData))
        }
    }

    private static func applyHeaders(_ request: inout URLRequest, token: String) {
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }

    private static func message(from data: Data) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let text = json["message"] as? String {
            return text
        }
        return ""
    }
}
