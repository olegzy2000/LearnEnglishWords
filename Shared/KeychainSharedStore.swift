import Foundation
import Security

/// Общий доступ к данным виджета через Keychain — запасной путь для сборок,
/// где App Group недоступен (бесплатный Apple ID + Sideloadly / AltStore / Xcode Personal Team).
///
/// Как это работает без App Group:
/// - профиль бесплатной команды (Personal Team) содержит `keychain-access-groups = [TEAMID.*]`,
///   поэтому подпись приложения обычно разрешает любую группу с префиксом команды;
/// - расширение-виджет всегда может читать свою дефолтную группу `TEAMID.<bundle-id-виджета>`;
/// - приложение пишет снимок во все группы-кандидаты, которые принимает его подпись,
///   а виджет читает самый свежий снимок из доступных ему групп.
final class KeychainSharedStore {
    static let shared = KeychainSharedStore()

    private let queue = DispatchQueue(label: "com.olegzy2000.learnwords.keychain")

    private init() {}

    // MARK: - Кэш групп-кандидатов (потокобезопасно, без гонок lazy var)

    private static let candidatesLock = NSLock()
    private static var cachedCandidates: [String]?

    /// Группы-кандидаты для этого процесса. Пустой список, пока пробный элемент
    /// в Keychain недоступен (например, устройство ещё не разблокировано после перезагрузки),
    /// поэтому при пустом результате пробуем снова при следующем обращении.
    private var candidates: [String] {
        Self.candidatesLock.lock()
        defer { Self.candidatesLock.unlock() }
        if let cached = Self.cachedCandidates { return cached }
        let computed = Self.makeCandidates()
        if !computed.isEmpty { Self.cachedCandidates = computed }
        return computed
    }

    /// Группы, вычисленные для текущего процесса (для диагностики на экране настроек).
    var resolvedGroups: [String] { candidates }

    // MARK: - Публичный API

    /// Доступен ли общий Keychain этому процессу (есть хотя бы одна группа-кандидат).
    var isAvailable: Bool { !candidates.isEmpty }

    /// Сохраняет снимок во все группы, которые принимает подпись процесса.
    /// Возвращает true, если запись прошла хотя бы в одну группу.
    @discardableResult
    func save(_ snapshot: SyncSnapshot) -> Bool {
        guard let data = try? JSONEncoder().encode(snapshot) else { return false }
        return queue.sync { () -> Bool in
            let groups = candidates
            guard !groups.isEmpty else { return false }
            var saved = false
            for group in groups where write(data, group: group) {
                saved = true
            }
            return saved
        }
    }

    /// Читает самый свежий снимок среди доступных групп.
    func load() -> SyncSnapshot? {
        return queue.sync { () -> SyncSnapshot? in
            let groups = candidates
            guard !groups.isEmpty else { return nil }
            var newest: SyncSnapshot?
            for group in groups {
                guard let data = read(group: group),
                      let snapshot = try? JSONDecoder().decode(SyncSnapshot.self, from: data) else { continue }
                if newest == nil || snapshot.updatedAt > newest!.updatedAt {
                    newest = snapshot
                }
            }
            return newest
        }
    }

    /// Удаляет снимки из всех доступных групп.
    func clear() {
        queue.sync {
            for group in candidates {
                SecItemDelete(baseQuery(group: group) as CFDictionary)
            }
        }
    }

    // MARK: - Группы-кандидаты

    /// Порядок кандидатов:
    /// 1) `<TEAM>.<app>.shared` — явная общая группа (платный аккаунт, Xcode-подпись, wildcard);
    /// 2) `<TEAM>.<app>.widget` — дефолтная группа виджета (бесплатный Apple ID + Sideloadly/AltStore);
    /// 3) `<TEAM>.*` — буквальный wildcard из профиля, если подписант скопировал его в entitlements.
    private static func makeCandidates() -> [String] {
        guard let prefix = teamPrefix() else { return [] }
        let appID = appBundleID()
        return [
            "\(prefix).\(appID).\(AppConfig.sharedKeychainName)",
            "\(prefix).\(appID)\(AppConfig.widgetBundleIDSuffix)",
            "\(prefix).*",
        ]
    }

    /// Префикс команды (Team ID) берём из дефолтной группы Keychain текущего процесса.
    private static func teamPrefix() -> String? {
        guard let own = ownDefaultAccessGroup() else { return nil }
        if own.hasSuffix(".*") {
            return String(own.dropLast(2))
        }
        if let dot = own.firstIndex(of: ".") {
            return String(own[..<dot])
        }
        return nil
    }

    /// Bundle ID основного приложения (у виджета отрезаем суффикс `.widget`).
    private static func appBundleID() -> String {
        if let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty {
            if bundleID.hasSuffix(AppConfig.widgetBundleIDSuffix) {
                return String(bundleID.dropLast(AppConfig.widgetBundleIDSuffix.count))
            }
            return bundleID
        }
        return AppConfig.appBundleID
    }

    /// Дефолтная группа Keychain текущего процесса: пробный элемент пишется без
    /// `kSecAttrAccessGroup`, затем из его атрибутов читается фактическая группа
    /// (конкретная `TEAMID.<bundle>`, буквальный `TEAMID.*` или группа App Group).
    private static func ownDefaultAccessGroup() -> String? {
        let probeService = "learnwords.keychain.probe"
        let probeAccount = UUID().uuidString
        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: probeService,
            kSecAttrAccount as String: probeAccount,
            kSecValueData as String: Data("probe".utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess || addStatus == errSecDuplicateItem else { return nil }
        defer {
            SecItemDelete([
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: probeService,
                kSecAttrAccount as String: probeAccount,
            ] as CFDictionary)
        }
        let readQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: probeService,
            kSecAttrAccount as String: probeAccount,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(readQuery as CFDictionary, &result)
        guard status == errSecSuccess, let attributes = result as? [String: Any] else { return nil }
        return attributes[kSecAttrAccessGroup as String] as? String
    }

    // MARK: - Операции с Keychain

    private func baseQuery(group: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: AppConfig.keychainService,
            kSecAttrAccount as String: AppConfig.keychainAccount,
            kSecAttrAccessGroup as String: group,
        ]
    }

    /// Запись в конкретную группу. `false`, если подпись не даёт доступ к группе
    /// (errSecMissingEntitlement) или Keychain сейчас недоступен.
    private func write(_ data: Data, group: String) -> Bool {
        let query = baseQuery(group: group)
        let addQuery = query.merging([
            kSecValueData as String: data,
            // Виджет на экране блокировки должен читать снимок при заблокированном
            // (но уже разблокированном после перезагрузки) устройстве.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]) { _, new in new }
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus == errSecSuccess { return true }
        guard addStatus == errSecDuplicateItem else { return false }
        let update: [String: Any] = [kSecValueData as String: data]
        return SecItemUpdate(query as CFDictionary, update as CFDictionary) == errSecSuccess
    }

    private func read(group: String) -> Data? {
        var query = baseQuery(group: group)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return data
    }
}

