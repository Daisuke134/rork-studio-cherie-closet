import Foundation
import SwiftData
import Testing
import SwiftUI
@testable import STUDIOCHERIE

@Suite(.serialized)
@MainActor
struct ClosetPersistenceTests {
    @Test func wideGarmentHasWhiteSpaceAboveAndBelow() throws {
        let data = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 80)).pngData { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 120, height: 80))
        }
        let item = ClosetItem(category: .tops, imageData: data)
        let card = ClosetItemCard(item: item).frame(width: 150)
        let image = try #require(ImageRenderer(content: card).cgImage)
        for y in [8, 100, 192] {
            let sample = try #require(image.cropping(to: CGRect(x: 75, y: y, width: 1, height: 1)))
            var pixel = [UInt8](repeating: 0, count: 4)
            let context = try #require(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            #expect(pixel.prefix(3).allSatisfy { y == 100 ? $0 < 10 : $0 > 245 })
        }
    }

    @Test func portraitPreviewAndRestoredCardShowBothEndsOfThePhoto() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let source = UIGraphicsImageRenderer(size: CGSize(width: 160, height: 360), format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 160, height: 360))
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 160, height: 35))
            UIColor.blue.setFill()
            ctx.fill(CGRect(x: 0, y: 325, width: 160, height: 35))
        }
        let data = try PhotoProcessor.process(try #require(source.pngData()), removesBackground: false)
        let preview = GarmentPhotoField(imageData: .constant(data), isProcessing: .constant(false))
            .frame(width: 300)
        let image = try #require(ImageRenderer(content: preview).cgImage)
        #expect(image.height > 410)
        try checkEnds(image, center: 150, height: 400)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let original = try openStore(at: directory.appendingPathComponent("original.store"))
        let top = ClosetItem(category: .tops, colorName: "ネイビー", imageData: data)
        top.colorNames = ["ネイビー", "グリーン"]
        original.mainContext.insert(top)
        try original.mainContext.save()
        let restored = try openStore(at: directory.appendingPathComponent("restored.store"))
        let archive = try ClosetBackup.export(from: original.mainContext)
        _ = try ClosetBackup.restore(archive, into: restored.mainContext)
        let item = try #require(restored.mainContext.fetch(FetchDescriptor<ClosetItem>()).first)
        #expect(item.imageData == data)
        #expect(item.colorNames == top.colorNames)
        let card = ClosetItemCard(item: item).frame(width: 150)
        try checkEnds(try #require(ImageRenderer(content: card).cgImage), center: 75, height: 200)
    }

    private func checkEnds(_ image: CGImage, center: Int, height: Int) throws {
        var pixel = [UInt8](repeating: 0, count: 4)
        for y in [8, height - 8] {
            let sample = try #require(image.cropping(to: CGRect(x: center, y: y, width: 1, height: 1)))
            let context = try #require(CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8,
                bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(sample, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            #expect(pixel[y == 8 ? 0 : 2] > 220)
            #expect(pixel[1] < 40)
        }
    }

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
