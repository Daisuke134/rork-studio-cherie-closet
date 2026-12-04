import Foundation
import SwiftData
import Testing
@testable import STUDIOCHERIE

@MainActor
struct ClosetPersistenceTests {
    @Test func reopensPreviousReleaseSchemaAndRestoresPhotosAndMetadata() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let url = directory.appendingPathComponent("default.store")
        let photo = Data([0x43, 0x48, 0x45, 0x52, 0x49, 0x45])
        let date = Date(timeIntervalSinceReferenceDate: 1234)
        let id = try seedPreviousReleaseStore(at: url, photo: photo, date: date)

        let reopened = try openStore(at: url)
        let items = try reopened.mainContext.fetch(FetchDescriptor<ClosetItem>())
        #expect(items.count == 3)
        let backup = try ClosetBackup.export(from: reopened.mainContext)

        let recovery = try openStore(at: directory.appendingPathComponent("recovery.store"))
        let existing = ClosetItem(category: .bag, subLabel: "Keep existing")
        existing.id = try #require(items.first(where: { $0.status == .active })?.id)
        recovery.mainContext.insert(existing)
        try recovery.mainContext.save()

        let added = try ClosetBackup.restore(backup, into: recovery.mainContext)
        let repeated = try ClosetBackup.restore(backup, into: recovery.mainContext)
        #expect(added == 2)
        #expect(repeated == 0)
        let restored = try recovery.mainContext.fetch(FetchDescriptor<ClosetItem>())
        #expect(restored.count == 3)
        #expect(restored.first(where: { $0.id == existing.id })?.subLabel == "Keep existing")
        let item = try #require(restored.first(where: { $0.id == id }))
        #expect(item.imageData == photo)
        #expect(item.category == .tops)
        #expect(item.status == .stored)
        #expect(item.seasons == [.winter])
        #expect(item.subLabel == "Test garment")
        #expect(item.colorName == "Test color")
        #expect(item.colorHex == "#112233")
        #expect(item.brand == "Test brand")
        #expect(item.memo == "Test memo")
        #expect(item.addedAt == date)
        #expect(item.lastUsedAt == date)
        #expect(item.wearCount == 9)

        #expect(throws: DecodingError.self) {
            try ClosetBackup.restore(Data("{}".utf8), into: recovery.mainContext)
        }
        let unchanged = try recovery.mainContext.fetchCount(FetchDescriptor<ClosetItem>())
        #expect(unchanged == 3)
    }

    private func seedPreviousReleaseStore(at url: URL, photo: Data, date: Date) throws -> UUID {
        // The five model definitions are byte-identical at fbda654 (1.0.3)
        // and c126015 (1.0.4). This fixture recreates that schema on disk.
        let previous = try openStore(at: url)
        let item = ClosetItem(category: .tops, subLabel: "Test garment", colorName: "Test color",
                              colorHex: "#112233", brand: "Test brand", memo: "Test memo",
                              seasons: [.winter], imageData: photo, status: .stored)
        item.addedAt = date
        item.lastUsedAt = date
        item.wearCount = 9
        previous.mainContext.insert(item)
        previous.mainContext.insert(ClosetItem(category: .shoes))
        previous.mainContext.insert(ClosetItem(category: .dress, status: .decluttered))
        try previous.mainContext.save()
        return item.id
    }

    private func openStore(at url: URL) throws -> ModelContainer {
        let schema = STUDIOCHERIEApp.storeSchema
        let configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
