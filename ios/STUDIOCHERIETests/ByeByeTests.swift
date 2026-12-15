import Foundation
import SwiftData
import Testing
@testable import STUDIOCHERIE

@Suite(.serialized)
@MainActor
struct ByeByeTests {
    // MARK: State machine

    @Test func movingToBoxSetsStatusAndState() {
        let item = ClosetItem(category: .tops, subLabel: "白シャツ")
        item.moveToByeByeBox(.done, note: "サイズアウト")
        #expect(item.status == .decluttered)
        #expect(item.isInByeByeBox)
        #expect(item.byeByeState == .done)
        #expect(item.byeByeNote == "サイズアウト")
        #expect(item.byeByeAt != nil)
    }

    @Test func wantingHasNoDateAndRestoreClearsBoxMetadata() {
        let item = ClosetItem(category: .bag)
        item.moveToByeByeBox(.wanting)
        #expect(item.byeByeAt == nil)
        item.byeByeState = .missed
        #expect(item.byeByeAt != nil)
        item.restoreFromByeByeBox()
        #expect(item.status == .active)
        #expect(!item.isInByeByeBox)
        #expect(item.byeByeStateRaw == "")
        #expect(item.byeByeAt == nil)
    }

    @Test func legacyDeclutteredRowsReadAsWanting() {
        let legacy = ClosetItem(category: .shoes)
        legacy.status = .decluttered       // pre-#1400 row: no state recorded
        #expect(legacy.byeByeStateRaw == "")
        #expect(legacy.byeByeState == .wanting)
        #expect(legacy.isInByeByeBox)
    }

    @Test func eachStateRoundTripsThroughItsRawValue() {
        for state in ByeByeState.allCases {
            #expect(ByeByeEngine.displayState(raw: state.rawValue) == state)
            #expect(!state.label.isEmpty && !state.shortLabel.isEmpty)
        }
        #expect(ByeByeState.wanting.recordsDate == false)
        #expect(ByeByeState.done.recordsDate)
        #expect(ByeByeState.missed.recordsDate)
    }

    // MARK: Similarity scoring

    @Test func identicalCandidateScoresHigh() {
        let score = ByeByeEngine.score(
            candidateCategory: .tops, candidateColor: "ホワイト", candidateName: "白シャツ",
            itemCategory: .tops, itemColor: "ホワイト", itemName: "白シャツ"
        )
        #expect(score == 100)
        #expect(ByeByeEngine.shouldWarn(score: score))
    }

    @Test func differentCategoryColorAndNameScoresLow() {
        let score = ByeByeEngine.score(
            candidateCategory: .bag, candidateColor: "レッド", candidateName: "革のバッグ",
            itemCategory: .shoes, itemColor: "ブラック", itemName: "ローファー"
        )
        #expect(score < ByeByeEngine.alertThreshold)
        #expect(!ByeByeEngine.shouldWarn(score: score))
    }

    @Test func sameNeutralColorGetsPartialColorCredit() {
        let same = ByeByeEngine.score(
            candidateCategory: .tops, candidateColor: "白", candidateName: "a",
            itemCategory: .tops, itemColor: "ホワイト", itemName: "b"
        )
        let none = ByeByeEngine.score(
            candidateCategory: .tops, candidateColor: "レッド", candidateName: "a",
            itemCategory: .tops, itemColor: "ブルー", itemName: "b"
        )
        #expect(same > none)
    }

    @Test func nameSimilarityIsSymmetricAndBounded() {
        let a = ByeByeEngine.nameSimilarity("黒のロングコート", "黒のショートコート")
        let b = ByeByeEngine.nameSimilarity("黒のショートコート", "黒のロングコート")
        #expect(a == b)
        #expect(a > 0 && a <= 1)
        #expect(ByeByeEngine.nameSimilarity("", "x") == 0)
        #expect(ByeByeEngine.nameSimilarity("シャツ", "シャツ") == 1)
    }

    @Test func thresholdIsInclusiveAt55() {
        #expect(ByeByeEngine.shouldWarn(score: 55))
        #expect(!ByeByeEngine.shouldWarn(score: 54))
        #expect(ByeByeEngine.alertThreshold == 55)
    }

    // MARK: Best match over real box items

    private func makeContext() throws -> ModelContext {
        let schema = Schema([ClosetItem.self, Inspiration.self, Outfit.self, MaybeBuyItem.self, AppSettings.self])
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        return ModelContext(container)
    }

    @Test func bestMatchIgnoresNonBoxItemsAndReturnsTheBoxTwin() throws {
        let context = try makeContext()
        let active = ClosetItem(category: .tops, subLabel: "白シャツ", colorName: "ホワイト")
        let inBox = ClosetItem(category: .tops, subLabel: "白シャツ", colorName: "ホワイト")
        inBox.moveToByeByeBox(.missed)
        context.insert(active)
        context.insert(inBox)

        let match = ByeByeEngine.bestMatch(
            candidateCategory: .tops, candidateColor: "ホワイト", candidateName: "白シャツ",
            in: [active, inBox]
        )
        #expect(match?.itemID == inBox.id)
        #expect(match?.score == 100)
    }

    @Test func bestMatchIsNilWhenOnlyActiveOrUnrelated() throws {
        let context = try makeContext()
        let active = ClosetItem(category: .tops, subLabel: "白シャツ", colorName: "ホワイト")
        context.insert(active)
        #expect(ByeByeEngine.bestMatch(candidateCategory: .tops, candidateColor: "ホワイト",
                                       candidateName: "白シャツ", in: [active]) == nil)

        let unrelated = ClosetItem(category: .shoes, subLabel: "ローファー", colorName: "ブラック")
        unrelated.moveToByeByeBox(.done)
        context.insert(unrelated)
        #expect(ByeByeEngine.bestMatch(candidateCategory: .bag, candidateColor: "レッド",
                                       candidateName: "革のバッグ", in: [unrelated]) == nil)
    }

    @Test func bestMatchBreaksTiesByEarlierAddedAt() throws {
        let context = try makeContext()
        let older = ClosetItem(category: .tops, subLabel: "白シャツ", colorName: "ホワイト")
        older.addedAt = Date(timeIntervalSinceReferenceDate: 100)
        older.moveToByeByeBox(.done)
        let newer = ClosetItem(category: .tops, subLabel: "白シャツ", colorName: "ホワイト")
        newer.addedAt = Date(timeIntervalSinceReferenceDate: 900)
        newer.moveToByeByeBox(.done)
        context.insert(older)
        context.insert(newer)

        let match = ByeByeEngine.bestMatch(candidateCategory: .tops, candidateColor: "ホワイト",
                                           candidateName: "白シャツ", in: [newer, older])
        #expect(match?.itemID == older.id)
    }

    // MARK: Backup round-trip (#1396 data layer must survive)

    @Test func backupRoundTripsBoxFieldsAndKeepsPhotos() throws {
        let source = try makeContext()
        let item = ClosetItem(category: .outer, subLabel: "トレンチ", imageData: Data([1, 2, 3]))
        item.moveToByeByeBox(.done, note: "流行遅れ")
        item.byeByeMemoryPhotoData = Data([9, 8, 7])
        source.insert(item)
        try source.save()

        let data = try ClosetBackup.export(from: source)
        let target = try makeContext()
        let restored = try ClosetBackup.restore(data, into: target)
        #expect(restored == 1)

        let items = try target.fetch(FetchDescriptor<ClosetItem>())
        let copy = try #require(items.first)
        #expect(copy.status == .decluttered)
        #expect(copy.byeByeState == .done)
        #expect(copy.byeByeNote == "流行遅れ")
        #expect(copy.byeByeMemoryPhotoData == Data([9, 8, 7]))
        #expect(copy.imageData == Data([1, 2, 3]))
    }

    @Test func v1BackupWithoutBoxFieldsStillRestores() throws {
        // A file written before #1400: no byeBye* keys, version 1.
        let id = UUID()
        let json = """
        {"version":1,"items":[{"id":"\(id.uuidString)","categoryRaw":"トップス","subLabel":"旧シャツ",\
        "colorName":"","colorHex":"#1F1A17","brand":"","memo":"","seasonsRaw":[],"statusRaw":"断捨離BOX",\
        "addedAt":700000000,"wearCount":0}]}
        """
        let target = try makeContext()
        let restored = try ClosetBackup.restore(Data(json.utf8), into: target)
        #expect(restored == 1)
        let copy = try #require(try target.fetch(FetchDescriptor<ClosetItem>()).first)
        #expect(copy.status == .decluttered)
        #expect(copy.byeByeStateRaw == "")
        #expect(copy.byeByeState == .wanting)   // legacy row reads as "お別れしたい"
        #expect(copy.byeByeMemoryPhotoData == nil)
    }

    @Test func backupRoundTripsMultipleColors() throws {
        let source = try makeContext()
        let item = ClosetItem(category: .tops, subLabel: "チェックシャツ", colorName: "グリーン", colorHex: "#5F7A55")
        item.colorNames = ["グリーン", "ネイビー", "グレー"]
        source.insert(item)
        try source.save()
        let data = try ClosetBackup.export(from: source)
        let target = try makeContext()
        #expect(try ClosetBackup.restore(data, into: target) == 1)
        let copy = try #require(try target.fetch(FetchDescriptor<ClosetItem>()).first)
        #expect(copy.colorNames == ["グリーン", "ネイビー", "グレー"])
        #expect(copy.colorName == "グリーン")
    }

    @Test func legacyItemWithoutColorListReadsPrimaryColor() throws {
        let item = ClosetItem(category: .tops, colorName: "ネイビー", colorHex: "#2A3450")
        #expect(item.colorNamesRaw.isEmpty)
        #expect(item.colorNames == ["ネイビー"])
    }
}
