//
//  ByeBye.swift
//  Feature: 断捨離ボックス「Bye-Bye box」 (#1400)
//
//  Three states for something you are letting go of, photos kept, and a
//  deterministic "you almost bought this again" alarm. Pure logic lives here
//  (Foundation only) so it is unit-testable without a SwiftData container.
//

import Foundation

enum ByeByeState: String, Codable, CaseIterable, Identifiable {
    case wanting = "wanting"   // お別れしたい
    case done = "done"         // お別れした
    case missed = "missed"     // お別れしたけど惜しい

    var id: String { rawValue }

    var label: String {
        switch self {
        case .wanting: return "お別れしたい"
        case .done: return "お別れした"
        case .missed: return "お別れしたけど惜しい"
        }
    }

    /// Short label for the segmented control.
    var shortLabel: String {
        switch self {
        case .wanting: return "お別れしたい"
        case .done: return "お別れした"
        case .missed: return "惜しい"
        }
    }

    var symbol: String {
        switch self {
        case .wanting: return "hand.raised"
        case .done: return "checkmark"
        case .missed: return "heart"
        }
    }

    /// Only items that actually left the closet (done / missed) carry a date.
    var recordsDate: Bool {
        switch self {
        case .wanting: return false
        case .done, .missed: return true
        }
    }
}

enum ByeByeEngine {
    static let alertThreshold = 55

    static let neutralColors: Set<String> = [
        "ホワイト", "白", "ブラック", "黒", "グレー", "グレイ", "ベージュ", "ブラウン", "ネイビー", "紺",
    ]

    struct Match: Identifiable, Equatable {
        let itemID: UUID
        let name: String
        let score: Int
        var id: UUID { itemID }
    }

    /// Legacy `.decluttered` rows were created before the box had states,
    /// so they read as "お別れしたい" until the owner picks one.
    static func displayState(raw: String) -> ByeByeState {
        ByeByeState(rawValue: raw) ?? .wanting
    }

    static func normalizeColor(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func isNeutral(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return neutralColors.contains { trimmed.contains($0) }
    }

    static func bigrams(_ text: String) -> Set<String> {
        let chars = Array(text.filter { !$0.isWhitespace })
        if chars.isEmpty { return [] }
        if chars.count == 1 { return [String(chars[0])] }
        var out = Set<String>()
        for i in 0..<(chars.count - 1) {
            out.insert(String(chars[i...(i + 1)]))
        }
        return out
    }

    /// Jaccard overlap of character bigrams, 0…1. Language-agnostic (works for 日本語).
    static func nameSimilarity(_ a: String, _ b: String) -> Double {
        let x = bigrams(a)
        let y = bigrams(b)
        let union = x.union(y)
        guard !union.isEmpty else { return 0 }
        return Double(x.intersection(y).count) / Double(union.count)
    }

    /// 0…100 deterministic similarity of a candidate against a closet item.
    static func score(
        candidateCategory: ItemCategory,
        candidateColor: String,
        candidateName: String,
        itemCategory: ItemCategory,
        itemColor: String,
        itemName: String
    ) -> Int {
        var score = 0
        if candidateCategory == itemCategory { score += 45 }

        let candidate = normalizeColor(candidateColor)
        let item = normalizeColor(itemColor)
        if !candidate.isEmpty && candidate == item {
            score += 25
        } else if !candidate.isEmpty && !item.isEmpty && isNeutral(candidateColor) && isNeutral(itemColor) {
            score += 15
        }

        score += Int((nameSimilarity(candidateName, itemName) * 30).rounded())
        return min(100, max(0, score))
    }

    /// Highest-scoring item already in the Bye-Bye box, or nil below the threshold.
    /// Deterministic: ties break on the earliest `addedAt`, then category label.
    static func bestMatch(
        candidateCategory: ItemCategory,
        candidateColor: String,
        candidateName: String,
        in items: [ClosetItem]
    ) -> Match? {
        let boxItems = items.filter { $0.status == .decluttered }
        var best: (item: ClosetItem, score: Int)?
        for item in boxItems {
            let s = score(
                candidateCategory: candidateCategory,
                candidateColor: candidateColor,
                candidateName: candidateName,
                itemCategory: item.category,
                itemColor: item.colorName,
                itemName: item.subLabel
            )
            guard s > 0 else { continue }
            if let current = best {
                if s > current.score ||
                    (s == current.score && item.addedAt < current.item.addedAt) {
                    best = (item, s)
                }
            } else {
                best = (item, s)
            }
        }
        guard let winner = best, winner.score >= alertThreshold else { return nil }
        return Match(
            itemID: winner.item.id,
            name: winner.item.subLabel.isEmpty ? tr(winner.item.category.rawValue) : winner.item.subLabel,
            score: winner.score
        )
    }

    static func shouldWarn(score: Int) -> Bool {
        score >= alertThreshold
    }
}
