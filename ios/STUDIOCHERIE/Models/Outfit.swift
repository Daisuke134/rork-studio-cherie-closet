//
//  Outfit.swift
//

import Foundation
import SwiftData

@Model
final class Outfit {
    var id: UUID = UUID()
    var title: String = ""
    var itemIDsRaw: [String] = [] // UUID strings of ClosetItems
    var inspirationIDRaw: String?
    var memo: String = ""
    var createdAt: Date = Date()
    var wornDates: [Date] = []
    /// お気に入りコーデ（2026-12-25 LINE要望）。Additive + defaulted for the CloudKit store.
    var isFavorite: Bool = false

    init(title: String = "", itemIDs: [UUID] = [], inspirationID: UUID? = nil, memo: String = "") {
        self.id = UUID()
        self.title = title
        self.itemIDsRaw = itemIDs.map(\.uuidString)
        self.inspirationIDRaw = inspirationID?.uuidString
        self.memo = memo
        self.createdAt = Date()
        self.wornDates = []
    }

    var itemIDs: [UUID] {
        get { itemIDsRaw.compactMap(UUID.init) }
        set { itemIDsRaw = newValue.map(\.uuidString) }
    }

    var inspirationID: UUID? {
        get { inspirationIDRaw.flatMap(UUID.init) }
        set { inspirationIDRaw = newValue?.uuidString }
    }
}
