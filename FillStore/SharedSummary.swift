import Foundation
import Security

/// The widgets' copy of the progress, kept in the Keychain for installs without an App Group.
/// It holds only `WidgetState` values: no drinks and no profile.
enum SharedSummary {
    static let service = "com.harikumaran0507.fill.widget-summary"

    /// Keychain groups that the app and its widgets can both reach. Free signing may refuse the named group and
    /// accept only the literal `TEAM.*`.
    static let groups: [String?] = StoreContainer.teamPrefix().map {
        ["\($0).com.harikumaran0507.fill.shared", "\($0).*"]
    } ?? []

    /// Replaces the summary, or removes it when `entries` is nil. The last entry only marks where it ends.
    static func save(
        _ entries: [WidgetState]?,
        service: String = SharedSummary.service,
        groups: [String?] = SharedSummary.groups
    ) -> OSStatus {
        guard let entries else {
            let status = SecItemDelete(query(service) as CFDictionary)
            return status == errSecItemNotFound ? errSecSuccess : status
        }
        guard let data = try? JSONEncoder().encode(entries) else { return errSecParam }
        let update = SecItemUpdate(query(service) as CFDictionary, [kSecValueData: data] as CFDictionary)
        if update != errSecItemNotFound { return update }

        var item = query(service)
        item[kSecValueData] = data
        // Widgets also refresh while the iPhone is locked. The summary never leaves this device.
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        var status = errSecMissingEntitlement
        for group in groups {
            item[kSecAttrAccessGroup] = group
            status = SecItemAdd(item as CFDictionary, nil)
            if status == errSecSuccess { break }
        }
        return status
    }

    /// Nil when there is no summary or this install cannot read it.
    static func load(service: String = SharedSummary.service) -> [WidgetState]? {
        // Without a group, iOS searches every group this process may use.
        var search = query(service)
        search[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return try? JSONDecoder().decode([WidgetState].self, from: data)
    }

    /// The states to show from `now` on, and when they run out. Nil once they have.
    static func current(
        _ entries: [WidgetState],
        at now: Date
    ) -> (states: [WidgetState], end: Date)? {
        guard let end = entries.last?.date, now < end else { return nil }
        let states = entries.dropLast()
        let first = states.lastIndex { $0.date <= now } ?? states.startIndex
        return (Array(states[first...]), end)
    }

    private static func query(_ service: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "progress"]
    }
}
