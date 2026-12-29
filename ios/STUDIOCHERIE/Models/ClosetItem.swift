//
//  ClosetItem.swift
//

import Foundation
import SwiftData
import SwiftUI

enum ItemCategory: String, CaseIterable, Codable, Identifiable {
    case tops = "トップス"
    case bottoms = "ボトムス"
    case outer = "アウター"
    case dress = "ワンピース"
    case shoes = "シューズ"
    case bag = "バッグ"
    case accessory = "アクセサリー"
    case other = "その他"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .tops: "tshirt"
        case .bottoms: "rectangle.portrait"
        case .outer: "jacket"
        case .dress: "person.crop.rectangle"
        case .shoes: "shoe"
        case .bag: "bag"
        case .accessory: "sparkles"
        case .other: "square.grid.2x2"
        }
    }
}

enum ItemSeason: String, CaseIterable, Codable, Identifiable {
    case spring = "春"
    case summer = "夏"
    case autumn = "秋"
    case winter = "冬"
    var id: String { rawValue }
}

enum ItemStatus: String, Codable, CaseIterable {
    case active = "アクティブ"
    case stored = "保管庫"
    case decluttered = "断捨離BOX"
}

@Model
final class ClosetItem {
    var id: UUID = UUID()
    @Attribute(.externalStorage) var imageData: Data?
    var categoryRaw: String = ItemCategory.other.rawValue
    var subLabel: String = ""
    var colorName: String = ""
    var colorHex: String = "#1F1A17"
    /// All selected colours, in pick order (#1786). Additive + defaulted for the CloudKit store.
    var colorNamesRaw: [String] = []
    var brand: String = ""
    var memo: String = ""
    var seasonsRaw: [String] = []
    var statusRaw: String = ItemStatus.active.rawValue
    var addedAt: Date = Date()
    var lastUsedAt: Date?
    var wearCount: Int = 0

    // Bye-Bye box (#1400). Additive and defaulted so the CloudKit store (#1396)
    // migrates without a schema break. `status == .decluttered` means "in the box";
    // `byeByeStateRaw` is "" until the owner picks one of the three states.
    var byeByeStateRaw: String = ""
    var byeByeAt: Date?
    var byeByeNote: String = ""
    @Attribute(.externalStorage) var byeByeMemoryPhotoData: Data?

    init(
        category: ItemCategory,
        subLabel: String = "",
        colorName: String = "",
        colorHex: String = "#1F1A17",
        brand: String = "",
        memo: String = "",
        seasons: [ItemSeason] = [],
        imageData: Data? = nil,
        status: ItemStatus = .active
    ) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.subLabel = subLabel
        self.colorName = colorName
        self.colorHex = colorHex
        self.brand = brand
        self.memo = memo
        self.seasonsRaw = seasons.map(\.rawValue)
        self.imageData = imageData
        self.statusRaw = status.rawValue
        self.addedAt = Date()
        self.wearCount = 0
    }

    var category: ItemCategory {
        get { ItemCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var status: ItemStatus {
        get { ItemStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    var colorNames: [String] {
        get { colorNamesRaw.isEmpty ? (colorName.isEmpty ? [] : [colorName]) : colorNamesRaw }
        set { colorNamesRaw = newValue }
    }

    static let paletteHex: [String: String] = [
        "ホワイト": "#F5F1EA", "ベージュ": "#D8C7AB", "グレー": "#9C9892", "ブラック": "#1F1A17",
        "ネイビー": "#2A3450", "ブラウン": "#6B4F33", "カーキ": "#7A7A4F", "レッド": "#9E3A35",
        "ピンク": "#D8A8A0", "ブルー": "#5C7B9C", "グリーン": "#5F7A55", "イエロー": "#D9B760"
    ]

    func hasColor(_ keyword: String) -> Bool {
        colorNames.contains { $0.contains(keyword) }
    }

    var seasons: [ItemSeason] {
        get { seasonsRaw.compactMap { ItemSeason(rawValue: $0) } }
        set { seasonsRaw = newValue.map(\.rawValue) }
    }

    var monthsSinceLastUse: Int? {
        guard let last = lastUsedAt else {
            let comps = Calendar.current.dateComponents([.month], from: addedAt, to: Date())
            return comps.month
        }
        let comps = Calendar.current.dateComponents([.month], from: last, to: Date())
        return comps.month
    }

    /// Triggers the declutter prompt: not used 24 months and still active.
    var isDeclutterCandidate: Bool {
        status == .active && (monthsSinceLastUse ?? 0) >= 24
    }

    // MARK: Bye-Bye box (#1400)

    var isInByeByeBox: Bool { status == .decluttered }

    /// The chosen state; legacy `.decluttered` rows without one read as "お別れしたい".
    var byeByeState: ByeByeState {
        get { ByeByeEngine.displayState(raw: byeByeStateRaw) }
        set {
            byeByeStateRaw = newValue.rawValue
            if newValue.recordsDate {
                if byeByeAt == nil { byeByeAt = Date() }
            } else {
                byeByeAt = nil
            }
        }
    }

    /// Move into the box in one tap. Keeps the item photo and any memory photo.
    func moveToByeByeBox(_ state: ByeByeState, note: String = "") {
        status = .decluttered
        byeByeState = state
        if !note.isEmpty { byeByeNote = note }
    }

    /// Bring it back to the active closet and clear the box metadata.
    func restoreFromByeByeBox() {
        status = .active
        byeByeStateRaw = ""
        byeByeAt = nil
    }
}
