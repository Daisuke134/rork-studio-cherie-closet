//
//  MaybeBuyItem.swift
//  Feature 5: 買うか迷ったらまずアプリに入れて、どれだけ着回せるか考える
//

import Foundation
import SwiftData

enum MaybeBuyDecision: String, Codable, CaseIterable {
    case pending = "検討中"
    case bought = "購入"
    case skipped = "見送り"
}

@Model
final class MaybeBuyItem {
    var id: UUID = UUID()
    @Attribute(.externalStorage) var imageData: Data?
    var name: String = ""
    var categoryRaw: String = ItemCategory.other.rawValue
    var colorName: String = ""
    var price: Double = 0
    var note: String = ""
    var decisionRaw: String = MaybeBuyDecision.pending.rawValue
    var addedAt: Date = Date()
    // Issue #1399 — generated try-on result and the body photo it was made from.
    @Attribute(.externalStorage) var tryOnImageData: Data?

    init(
        name: String,
        category: ItemCategory,
        colorName: String = "",
        price: Double = 0,
        note: String = "",
        imageData: Data? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.categoryRaw = category.rawValue
        self.colorName = colorName
        self.price = price
        self.note = note
        self.imageData = imageData
        self.decisionRaw = MaybeBuyDecision.pending.rawValue
        self.addedAt = Date()
        self.tryOnImageData = nil
    }

    var category: ItemCategory {
        get { ItemCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }
    var decision: MaybeBuyDecision {
        get { MaybeBuyDecision(rawValue: decisionRaw) ?? .pending }
        set { decisionRaw = newValue.rawValue }
    }
}
