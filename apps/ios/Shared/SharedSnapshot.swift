import Foundation
import Security

/// Only the filtered glance is shared. The first access group on each target stays private.
enum SharedSnapshot {
    private static var query: [String: Any]? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "GlanceAccessGroup") as? String,
            group.hasSuffix(".app.livora.glance"), !group.contains("$")
        else { return nil }
        return [
            kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "app.livora.glance",
            kSecAttrAccount as String: "today", kSecAttrAccessGroup as String: group,
        ]
    }
    static func read() -> WidgetState? {
        guard var request = query else { return nil }
        request[kSecReturnData as String] = true
        var match: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &match) == errSecSuccess, let data = match as? Data
        else { return nil }
        return try? JSONDecoder().decode(WidgetState.self, from: data)
    }
    static func write(_ state: WidgetState) {
        guard let key = query else { return }
        guard !state.generation.isEmpty, let value = try? JSONEncoder().encode(state) else {
            SecItemDelete(key as CFDictionary)
            return
        }
        let values: [String: Any] = [
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: value,
        ]
        let status = SecItemUpdate(key as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            SecItemAdd(key.merging(values) { $1 } as CFDictionary, nil)
        }
    }
}
