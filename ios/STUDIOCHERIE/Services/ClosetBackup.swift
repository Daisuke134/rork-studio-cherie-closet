import Foundation
import SwiftData

/// A portable closet snapshot. SwiftData stores photo bytes outside the database;
/// encoding them here makes the exported file self-contained.
///
/// v2 (#1400) adds the Bye-Bye box fields. v1 files written before the box existed
/// still restore because every new key is decoded with `decodeIfPresent`.
@MainActor
enum ClosetBackup {
    private struct Archive: Codable {
        var version = 2
        let items: [Entry]

        private enum CodingKeys: String, CodingKey { case version, items }

        init(items: [Entry]) { self.items = items }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
            items = try c.decode([Entry].self, forKey: .items)
        }
    }

    private struct Entry: Codable {
        let id: UUID
        let imageData: Data?
        let categoryRaw: String
        let subLabel: String
        let colorName: String
        let colorHex: String
        let colorNamesRaw: [String]
        let brand: String
        let memo: String
        let seasonsRaw: [String]
        let statusRaw: String
        let addedAt: Date
        let lastUsedAt: Date?
        let wearCount: Int
        let byeByeStateRaw: String
        let byeByeAt: Date?
        let byeByeNote: String
        let byeByeMemoryPhotoData: Data?

        private enum CodingKeys: String, CodingKey {
            case id, imageData, categoryRaw, subLabel, colorName, colorHex, colorNamesRaw, brand, memo
            case seasonsRaw, statusRaw, addedAt, lastUsedAt, wearCount
            case byeByeStateRaw, byeByeAt, byeByeNote, byeByeMemoryPhotoData
        }

        init(_ item: ClosetItem) {
            id = item.id
            imageData = item.imageData
            categoryRaw = item.categoryRaw
            subLabel = item.subLabel
            colorName = item.colorName
            colorHex = item.colorHex
            colorNamesRaw = item.colorNamesRaw
            brand = item.brand
            memo = item.memo
            seasonsRaw = item.seasonsRaw
            statusRaw = item.statusRaw
            addedAt = item.addedAt
            lastUsedAt = item.lastUsedAt
            wearCount = item.wearCount
            byeByeStateRaw = item.byeByeStateRaw
            byeByeAt = item.byeByeAt
            byeByeNote = item.byeByeNote
            byeByeMemoryPhotoData = item.byeByeMemoryPhotoData
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try c.decode(UUID.self, forKey: .id)
            imageData = try c.decodeIfPresent(Data.self, forKey: .imageData)
            categoryRaw = try c.decode(String.self, forKey: .categoryRaw)
            subLabel = try c.decode(String.self, forKey: .subLabel)
            colorName = try c.decode(String.self, forKey: .colorName)
            colorHex = try c.decode(String.self, forKey: .colorHex)
            colorNamesRaw = try c.decodeIfPresent([String].self, forKey: .colorNamesRaw) ?? []
            brand = try c.decode(String.self, forKey: .brand)
            memo = try c.decode(String.self, forKey: .memo)
            seasonsRaw = try c.decode([String].self, forKey: .seasonsRaw)
            statusRaw = try c.decode(String.self, forKey: .statusRaw)
            addedAt = try c.decode(Date.self, forKey: .addedAt)
            lastUsedAt = try c.decodeIfPresent(Date.self, forKey: .lastUsedAt)
            wearCount = try c.decode(Int.self, forKey: .wearCount)
            byeByeStateRaw = try c.decodeIfPresent(String.self, forKey: .byeByeStateRaw) ?? ""
            byeByeAt = try c.decodeIfPresent(Date.self, forKey: .byeByeAt)
            byeByeNote = try c.decodeIfPresent(String.self, forKey: .byeByeNote) ?? ""
            byeByeMemoryPhotoData = try c.decodeIfPresent(Data.self, forKey: .byeByeMemoryPhotoData)
        }

        func makeItem() -> ClosetItem {
            let item = ClosetItem(category: .other, subLabel: subLabel, colorName: colorName,
                                  colorHex: colorHex, brand: brand, memo: memo, imageData: imageData)
            item.id = id
            item.categoryRaw = categoryRaw
            item.colorNamesRaw = colorNamesRaw
            item.seasonsRaw = seasonsRaw
            item.statusRaw = statusRaw
            item.addedAt = addedAt
            item.lastUsedAt = lastUsedAt
            item.wearCount = wearCount
            item.byeByeStateRaw = byeByeStateRaw
            item.byeByeAt = byeByeAt
            item.byeByeNote = byeByeNote
            item.byeByeMemoryPhotoData = byeByeMemoryPhotoData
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
        guard archive.version == 1 || archive.version == 2 else { throw BackupError.unsupportedVersion }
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
