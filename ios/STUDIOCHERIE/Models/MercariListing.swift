//
//  MercariListing.swift
//  メルカリ出品サポート（2026-12-26 LINE要望「メルカリに出す機能はつけられるの？」）
//
//  一次確認（2026-12-26）: メルカリのフリマ向け公開出品APIは一般開発者に
//  提供されていない（公式APIはメルカリShops運営者向けのみ）。
//  そのため本機能は「出品文（タイトル・説明・価格目安）の自動生成＋
//  写真の共有シート」でメルカリへ渡す形とし、出品の確定は
//  メルカリ側で本人が行う。できない部分（自動出品）は正直に明示する。
//

import Foundation

struct MercariListingDraft: Equatable {
    let title: String
    let description: String
    /// 価格目安（円）。あくまで目安であり、相場の保証ではない。
    let suggestedPrice: Int

    var shareText: String {
        """
        \(title)

        \(description)

        価格目安: ¥\(suggestedPrice.formatted())
        """
    }
}

enum MercariListingGenerator {
    /// カテゴリ別の価格目安の起点（円）。ブランド・着用回数で調整する。
    static func basePrice(for category: ItemCategory) -> Int {
        switch category {
        case .tops: return 1_500
        case .bottoms: return 1_800
        case .outer: return 3_500
        case .dress: return 3_000
        case .shoes: return 2_500
        case .bag: return 3_000
        case .accessory: return 1_000
        case .other: return 1_000
        }
    }

    static func draft(
        category: ItemCategory,
        subLabel: String,
        brand: String,
        colorNames: [String],
        seasons: [ItemSeason],
        memo: String,
        wearCount: Int
    ) -> MercariListingDraft {
        let name = subLabel.isEmpty ? category.rawValue : subLabel
        var titleParts: [String] = []
        if !brand.isEmpty { titleParts.append(brand) }
        titleParts.append(name)
        if let color = colorNames.first { titleParts.append(color) }
        // メルカリの商品名上限（40文字）に収める
        let title = String(titleParts.joined(separator: " ").prefix(40))

        var lines: [String] = []
        lines.append("ご覧いただきありがとうございます。")
        lines.append("")
        lines.append("【商品】\(name)")
        if !brand.isEmpty { lines.append("【ブランド】\(brand)") }
        if !colorNames.isEmpty { lines.append("【カラー】\(colorNames.joined(separator: "・"))") }
        if !seasons.isEmpty {
            lines.append("【おすすめの季節】\(seasons.map(\.rawValue).joined(separator: "・"))")
        }
        lines.append("【状態】着用回数 \(wearCount)回ほど。自宅保管です。")
        if !memo.isEmpty {
            lines.append("")
            lines.append(memo)
        }
        lines.append("")
        lines.append("※素人採寸・素人検品のため、細かな傷や汚れは見落とす場合があります。")
        lines.append("※発送は2〜3日以内を予定しています。")
        lines.append("#\(category.rawValue) #クローゼット整理")

        var price = basePrice(for: category)
        if !brand.isEmpty { price = Int(Double(price) * 1.5) }
        if wearCount >= 10 { price = Int(Double(price) * 0.7) }
        // 100円単位に丸め、最低300円（メルカリの最低出品価格）
        price = max(300, (price / 100) * 100)

        return MercariListingDraft(
            title: title,
            description: lines.joined(separator: "\n"),
            suggestedPrice: price
        )
    }

    static func draft(for item: ClosetItem) -> MercariListingDraft {
        draft(
            category: item.category,
            subLabel: item.subLabel,
            brand: item.brand,
            colorNames: item.colorNames,
            seasons: item.seasons,
            memo: item.memo,
            wearCount: item.wearCount
        )
    }
}
