//
//  Keychain.swift
//  sleepy
//
//  Created by Chuah Cheng Hang on 1/6/26.
//

import Foundation
import Security

// Small wrapper over the keychain so the Anthropic API key isn't sitting in UserDefaults
// in plain text. One generic-password item per account string, scoped to this app's service.
enum Keychain {
    // Scopes our items so the bare account string can't collide with another app's generic
    // passwords, and so we only ever match/replace our own.
    private static let service = (Bundle.main.bundleIdentifier ?? "sleepyClaude") + ".secrets"

    // Items are stored `WhenUnlockedThisDeviceOnly`: the secret is readable only while the device
    // is unlocked, never syncs to iCloud Keychain, and is excluded from backups/device migration —
    // so a credential like the API key can't leak off this machine.
    private static func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    @discardableResult
    static func save(_ value: String, for account: String) -> Bool {
        SecItemDelete(baseQuery(account) as CFDictionary) // replace any existing value.
        guard !value.isEmpty else { return true } // empty == clear the item.

        var attributes = baseQuery(account)
        attributes[kSecValueData as String] = Data(value.utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status != errSecSuccess {
            // Never log the value — only the failure code.
            print("Keychain save failed for \(account): \(status)")
            return false
        }
        return true
    }

    static func load(_ account: String) -> String? {
        if let value = read(baseQuery(account)) { return value }

        // One-time migration: an earlier build stored the item with no service attribute (and no
        // device-only accessibility). If we find such a legacy item, move it into the scoped,
        // non-syncing form so the user's saved key isn't silently lost on update.
        let legacyQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: account,
        ]
        guard let legacy = read(legacyQuery) else { return nil }
        SecItemDelete(legacyQuery as CFDictionary) // remove the unscoped original first
        save(legacy, for: account)                 // re-store under the hardened scheme
        return legacy
    }

    private static func read(_ query: [String: Any]) -> String? {
        var query = query
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else { return nil }
        return value
    }
}
