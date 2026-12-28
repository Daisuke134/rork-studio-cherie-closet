import Foundation

// SwiftUI localizes literals. Strings assembled outside a view, including
// display names computed from persisted Japanese identifiers, use the same table.
nonisolated func tr(_ key: String, _ arguments: CVarArg...) -> String {
    let text = Bundle.main.localizedString(forKey: key, value: key, table: nil)
    guard !arguments.isEmpty else { return text }
    return String(format: text, locale: Locale.current, arguments: arguments)
}
