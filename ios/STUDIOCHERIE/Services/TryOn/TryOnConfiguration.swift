//
//  TryOnConfiguration.swift
//  Issue #1399 — 写真で全身に試着（まずは無料、課金は未決）
//
//  The provider API key never ships in the app. The app talks to our own
//  relay (`POST {base}/manager/tryon`), which holds the FASHN key.
//  Everything here is build-time configuration, so the feature is OFF
//  until the relay route and the Info.plist keys exist.
//

import Foundation

enum TryOnProvider: String {
    /// Our relay in front of FASHN Try-On v1.6 (default, no key in the app).
    case managerProxy
}

struct TryOnConfiguration {
    let isEnabled: Bool
    let provider: TryOnProvider
    let proxyBaseURL: URL?
    /// App-scoped token for the relay — NOT the provider key. Leaking it costs
    /// quota, never the provider account; the relay rate-limits per device.
    let appToken: String

    static let disabled = TryOnConfiguration(isEnabled: false, provider: .managerProxy, proxyBaseURL: nil, appToken: "")

    static func fromBundle(_ bundle: Bundle = .main) -> TryOnConfiguration {
        func string(_ key: String) -> String {
            (bundle.object(forInfoDictionaryKey: key) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        let enabled = (bundle.object(forInfoDictionaryKey: "TRYON_ENABLED") as? Bool)
            ?? (string("TRYON_ENABLED") as NSString).boolValue
        let base = string("MANAGER_PROXY_BASE_URL")
        let url = base.isEmpty ? nil : URL(string: base)
        let token = string("MANAGER_APP_TOKEN")
        return TryOnConfiguration(
            isEnabled: enabled && url != nil && !token.isEmpty,
            provider: .managerProxy,
            proxyBaseURL: url,
            appToken: token
        )
    }

    var isUsable: Bool { isEnabled && proxyBaseURL != nil && !appToken.isEmpty }
}
