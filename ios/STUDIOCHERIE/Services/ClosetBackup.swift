import Foundation
import SwiftData

/// A portable closet snapshot. SwiftData stores photo bytes outside the database;
/// encoding them here makes the exported file self-contained.
@MainActor
enum ClosetBackup {
    private struct Archive: Codable {
        var version = 1
        let items: [Entry]
    }

    private struct Entry: Codable {
        let id: UUID
        let imageData: Data?
        let categoryRaw: String
        let subLabel: String
        let colorName: String
        let colorHex: String
        let brand: String
        let memo: String
        let seasonsRaw: [String]
        let statusRaw: String
        let addedAt: Date
        let lastUsedAt: Date?
        let wearCount: Int

        init(_ item: ClosetItem) {
            id = item.id
            imageData = item.imageData
            categoryRaw = item.categoryRaw
            subLabel = item.subLabel
            colorName = item.colorName
            colorHex = item.colorHex
            brand = item.brand
            memo = item.memo
            seasonsRaw = item.seasonsRaw
            statusRaw = item.statusRaw
            addedAt = item.addedAt
            lastUsedAt = item.lastUsedAt
            wearCount = item.wearCount
        }

        func makeItem() -> ClosetItem {
            let item = ClosetItem(category: .other, subLabel: subLabel, colorName: colorName,
                                  colorHex: colorHex, brand: brand, memo: memo, imageData: imageData)
            item.id = id
            item.categoryRaw = categoryRaw
            item.seasonsRaw = seasonsRaw
            item.statusRaw = statusRaw
            item.addedAt = addedAt
            item.lastUsedAt = lastUsedAt
            item.wearCount = wearCount
            return item
        }
    }

    enum BackupError: Error {
        case unsupportedVersion
        case duplicateID
    }

    static func export(from context: ModelContext) throws -> Data {
        try context.save()
        let items = try context.fetch(FetchDescriptor<ClosetItem>())
        return try JSONEncoder().encode(Archive(items: items.map(Entry.init)))
    }

    /// Merge by the original ID. Existing records win and a repeated import is safe.
    static func restore(_ data: Data, into context: ModelContext) throws -> Int {
        let archive = try JSONDecoder().decode(Archive.self, from: data)
        guard archive.version == 1 else { throw BackupError.unsupportedVersion }
        guard Set(archive.items.map(\.id)).count == archive.items.count else {
            throw BackupError.duplicateID
        }
        try context.save()
        let existingIDs = Set(try context.fetch(FetchDescriptor<ClosetItem>()).map(\.id))
        let missing = archive.items.filter { !existingIDs.contains($0.id) }
        for entry in missing {
            context.insert(entry.makeItem())
        }
        do {
            try context.save()
        } catch {
            // The preceding save committed any previously pending UI edits.
            context.rollback()
            throw error
        }
        return missing.count
    }
}
