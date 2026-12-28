//
//  OutfitSuggestionService.swift
//  Feature 3: 持っている服で理想に近づくコーデを自動提案
//  Feature 4: 理想を踏まえた買い足し提案
//

import Foundation

struct SuggestedOutfit: Identifiable {
    let id = UUID()
    let items: [ClosetItem]
    let score: Double
    let rationale: String
}

enum OutfitSuggestionService {
    /// Generates outfit combinations from the user's active closet that lean toward
    /// the supplied inspirations. Heuristic, no network — based on category coverage,
    /// season match, color affinity to inspiration tags/notes.
    static func suggest(
        from items: [ClosetItem],
        inspiredBy inspirations: [Inspiration],
        season: ItemSeason? = currentSeason(),
        limit: Int = 5
    ) -> [SuggestedOutfit] {
        let active = items.filter { $0.status == .active }
        guard !active.isEmpty else { return [] }

        let (inspoKeywords, labels) = inspirationKeywords(inspirations)

        let dresses = active.filter { $0.category == .dress }
        let tops = active.filter { $0.category == .tops }
        let bottoms = active.filter { $0.category == .bottoms }
        let outers = active.filter { $0.category == .outer }
        let shoes = active.filter { $0.category == .shoes }
        let bags = active.filter { $0.category == .bag }

        var results: [SuggestedOutfit] = []

        // Strategy A: dress-based outfits
        for dress in dresses.prefix(3) {
            var pieces: [ClosetItem] = [dress]
            if let s = pickBest(shoes, season: season, keywords: inspoKeywords, against: pieces) {
                pieces.append(s)
            }
            if let b = pickBest(bags, season: season, keywords: inspoKeywords, against: pieces) {
                pieces.append(b)
            }
            if let o = pickBest(outers, season: season, keywords: inspoKeywords, against: pieces) {
                pieces.append(o)
            }
            results.append(.init(
                items: pieces,
                score: scoreOutfit(pieces, season: season, keywords: inspoKeywords),
                rationale: rationaleText(for: pieces, keywords: labels)
            ))
        }

        // Strategy B: tops + bottoms based outfits
        for top in tops.prefix(4) {
            for bottom in bottoms.prefix(3) {
                var pieces: [ClosetItem] = [top, bottom]
                if let s = pickBest(shoes, season: season, keywords: inspoKeywords, against: pieces) {
                    pieces.append(s)
                }
                if let o = pickBest(outers, season: season, keywords: inspoKeywords, against: pieces) {
                    pieces.append(o)
                }
                if let b = pickBest(bags, season: season, keywords: inspoKeywords, against: pieces) {
                    pieces.append(b)
                }
                results.append(.init(
                    items: pieces,
                    score: scoreOutfit(pieces, season: season, keywords: inspoKeywords),
                    rationale: rationaleText(for: pieces, keywords: labels)
                ))
            }
        }

        // Deduplicate by item-id set
        var seen = Set<String>()
        let unique = results.filter { o in
            let key = o.items.map(\.id.uuidString).sorted().joined(separator: ",")
            guard !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }

        return Array(
            unique.sorted { $0.score > $1.score }.prefix(limit)
        )
    }

    /// Inspiration-aware buy suggestions.
    static func buySuggestions(
        for items: [ClosetItem],
        inspiredBy inspirations: [Inspiration]
    ) -> [BuySuggestion] {
        let base = SuggestionEngine.suggest(for: items)
        guard !inspirations.isEmpty else { return base }

        let keywords = inspirationKeywords(inspirations).keys

        // Promote suggestions whose category matches an inspiration vibe.
        // Then prepend tag-driven suggestions if obvious gaps exist.
        var augmented: [BuySuggestion] = []

        let activeCategories = Set(items.filter { $0.status == .active }.map(\.category))

        if keywords.contains(where: { ["きれいめ", "オフィス", "上品", "エレガント"].contains($0) }),
           !activeCategories.contains(.shoes) {
            augmented.append(.init(
                title: "きれいめパンプス",
                reason: "理想の上品スタイルに合う、きれいめのシューズが手持ちにありません。",
                symbol: "shoe", category: .shoes, priority: 12
            ))
        }
        if keywords.contains(where: { ["カジュアル", "シンプル", "デニム"].contains($0) }),
           !items.contains(where: { item in
               item.category == .bottoms && (item.subLabel.contains("デニム")
                   || englishStyles(in: item.subLabel).contains { $0.key == "デニム" })
           }) {
            augmented.append(.init(
                title: "上質なデニム",
                reason: "理想のシンプルカジュアルに、ベースになるデニムが1本あると一気に近づきます。",
                symbol: "rectangle.portrait", category: .bottoms, priority: 11
            ))
        }
        if keywords.contains(where: { ["華やか", "ワンピース", "おでかけ"].contains($0) }),
           !activeCategories.contains(.dress) {
            augmented.append(.init(
                title: "華やかワンピース",
                reason: "理想の華やかシーン用に、一着で決まるワンピースが不足しています。",
                symbol: "person.crop.rectangle", category: .dress, priority: 11
            ))
        }

        return (augmented + base).sorted { $0.priority > $1.priority }
    }

    // MARK: - Helpers

    private static func pickBest(
        _ pool: [ClosetItem],
        season: ItemSeason?,
        keywords: Set<String>,
        against existing: [ClosetItem]
    ) -> ClosetItem? {
        guard !pool.isEmpty else { return nil }
        let usedIds = Set(existing.map(\.id))
        let pool = pool.filter { !usedIds.contains($0.id) }
        guard !pool.isEmpty else { return nil }

        return pool.max { a, b in
            scoreItem(a, season: season, keywords: keywords)
                < scoreItem(b, season: season, keywords: keywords)
        }
    }

    private static func scoreItem(
        _ item: ClosetItem,
        season: ItemSeason?,
        keywords: Set<String>
    ) -> Double {
        var s: Double = 0
        if let season, item.seasons.contains(season) { s += 2 }
        let neutrals = ["白","黒","ベージュ","ブラウン","ネイビー","グレー","ホワイト","ブラック"]
        if neutrals.contains(where: { item.hasColor($0) }) { s += 1 }
        let styles = keywords.isEmpty ? [] : englishStyles(in: item.subLabel + " " + item.memo)
        for kw in keywords {
            if item.subLabel.contains(kw) || item.memo.contains(kw) || item.hasColor(kw)
                || styles.contains(where: { $0.key == kw }) {
                s += 1.5
            }
        }
        // Newer items slight boost
        let days = max(1, Int(Date().timeIntervalSince(item.addedAt) / 86400))
        s += max(0, 1 - Double(days) / 365.0)
        return s
    }

    private static func scoreOutfit(
        _ items: [ClosetItem],
        season: ItemSeason?,
        keywords: Set<String>
    ) -> Double {
        let categories = Set(items.map(\.category))
        var coverage: Double = 0
        if categories.contains(.tops) || categories.contains(.dress) { coverage += 2 }
        if categories.contains(.bottoms) || categories.contains(.dress) { coverage += 2 }
        if categories.contains(.shoes) { coverage += 1.5 }
        if categories.contains(.bag) { coverage += 0.5 }
        if categories.contains(.outer) { coverage += 0.5 }
        let itemScores = items.reduce(0.0) { $0 + scoreItem($1, season: season, keywords: keywords) }
        return coverage + itemScores / Double(max(1, items.count))
    }

    private static func rationaleText(for items: [ClosetItem], keywords: Set<String>) -> String {
        let cats = items.map(\.category.rawValue).joined(separator: " × ")
        if !keywords.isEmpty {
            return "理想の「\(keywords.prefix(2).joined(separator: "・"))」に近い印象。\(cats) の組み合わせ。"
        }
        return "\(cats) の落ち着いた組み合わせ。"
    }

    // Match whole English words to the same rules as Japanese input.
    // Keep the user's wording for the explanation. Never rewrite a saved tag.
    private static let styleKeys = [
        "elegant": "エレガント", "polished": "きれいめ", "chic": "きれいめ",
        "office": "オフィス", "work": "オフィス", "casual": "カジュアル",
        "simple": "シンプル", "minimal": "シンプル", "denim": "デニム",
        "jeans": "デニム", "dress": "ワンピース", "party": "華やか",
        "date": "おでかけ", "natural": "ナチュラル"
    ]

    private static func englishStyles(in text: String) -> [(key: String, label: String)] {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).compactMap { word in
            guard let key = styleKeys[word.lowercased()] else { return nil }
            return (key, String(word))
        }
    }

    private static func inspirationKeywords(_ inspirations: [Inspiration]) -> (keys: Set<String>, labels: Set<String>) {
        var labels: [String: String] = [:]
        for i in inspirations {
            for tag in i.tagsRaw {
                let terms = englishStyles(in: tag)
                if terms.isEmpty { labels[tag] = tag }
                for term in terms { labels[term.key] = term.label }
            }
            let blob = i.title + " " + i.note
            for kw in [
                "きれいめ","カジュアル","シンプル","華やか","上品","エレガント",
                "オフィス","おでかけ","デニム","ワンピース","モード","ナチュラル"
            ] where blob.contains(kw) {
                labels[kw] = kw
            }
            for term in englishStyles(in: blob) { labels[term.key] = term.label }
        }
        return (Set(labels.keys), Set(labels.values))
    }

    private static func currentSeason() -> ItemSeason {
        let m = Calendar.current.component(.month, from: Date())
        switch m {
        case 3...5: return .spring
        case 6...8: return .summer
        case 9...11: return .autumn
        default: return .winter
        }
    }
}
