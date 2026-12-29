import Foundation
import Testing
import Vision
@testable import STUDIOCHERIE

@Suite struct FirstClothesAutoTagTests {
    @Test func categoryReadsClothingIdentifiers() {
        #expect(GarmentAutoTagger.category(forIdentifier: "jacket") == .outer)
        #expect(GarmentAutoTagger.category(forIdentifier: "lab_coat") == .outer)
        #expect(GarmentAutoTagger.category(forIdentifier: "shirt") == .tops)
        #expect(GarmentAutoTagger.category(forIdentifier: "t-shirt") == .tops)
        #expect(GarmentAutoTagger.category(forIdentifier: "blouse") == .tops)
        #expect(GarmentAutoTagger.category(forIdentifier: "jeans") == .bottoms)
        #expect(GarmentAutoTagger.category(forIdentifier: "skirt") == .bottoms)
        #expect(GarmentAutoTagger.category(forIdentifier: "wedding_dress") == .dress)
        #expect(GarmentAutoTagger.category(forIdentifier: "sneaker") == .shoes)
        #expect(GarmentAutoTagger.category(forIdentifier: "high_heel") == .shoes)
        #expect(GarmentAutoTagger.category(forIdentifier: "handbag") == .bag)
        #expect(GarmentAutoTagger.category(forIdentifier: "sunhat") == .accessory)
    }

    @Test func categoryIgnoresNonClothingIdentifiers() {
        #expect(GarmentAutoTagger.category(forIdentifier: "clothing") == nil)
        #expect(GarmentAutoTagger.category(forIdentifier: "dressage") == nil)
        #expect(GarmentAutoTagger.category(forIdentifier: "closet") == nil)
        #expect(GarmentAutoTagger.category(forIdentifier: "puffer_fish") == nil)
    }

    @Test func categoryPrefersMostConfidentGarmentLabel() {
        #expect(GarmentAutoTagger.category(matching: [
            (identifier: "clothing", confidence: 0.95),
            (identifier: "jeans", confidence: 0.30),
        ]) == .bottoms)
        #expect(GarmentAutoTagger.category(matching: [
            (identifier: "shirt", confidence: 0.15),
            (identifier: "jacket", confidence: 0.60),
        ]) == .outer)
        #expect(GarmentAutoTagger.category(matching: [
            (identifier: "jeans", confidence: 0.01),
        ]) == nil)
    }

    @Test func categoryThresholdRejectsLowConfidenceGuesses() {
        #expect(GarmentAutoTagger.minimumCategoryConfidence == 0.1)
        #expect(GarmentAutoTagger.category(matching: [(identifier: "jeans", confidence: 0.02)]) == nil)
        #expect(GarmentAutoTagger.category(matching: [(identifier: "jeans", confidence: 0.05)]) == nil)
        #expect(GarmentAutoTagger.category(matching: [(identifier: "jeans", confidence: 0.099)]) == nil)
        #expect(GarmentAutoTagger.category(matching: [(identifier: "jeans", confidence: 0.1)]) == .bottoms)

        let untouched = GarmentAutoTagSelection(category: nil, colorNames: [])
        let lowConfidenceTag = GarmentTag(
            category: GarmentAutoTagger.category(matching: [(identifier: "jeans", confidence: 0.08)]),
            colorNames: ["ホワイト"]
        )
        let applied = GarmentAutoTagger.apply(lowConfidenceTag, to: untouched, baseline: untouched)
        #expect(applied.category == nil)
        #expect(applied.appliedCategory == nil)
        #expect(applied.colorNames == ["ホワイト"])
        #expect(applied.appliedColorNames == ["ホワイト"])
        #expect(applied.note == tr("写真から %@ を入れました。種類は下のチップで選んでください。", tr("ホワイト")))
    }

    @Test func registrationUsesTopsAsDefaultOnlyWithoutAPhoto() {
        #expect(GarmentAutoTagger.registrationCategory(nil, hasPhoto: true) == nil)
        #expect(GarmentAutoTagger.registrationCategory(.bottoms, hasPhoto: true) == .bottoms)
        #expect(GarmentAutoTagger.registrationCategory(.tops, hasPhoto: true) == .tops)
        #expect(GarmentAutoTagger.registrationCategory(nil, hasPhoto: false) == .tops)
        #expect(GarmentAutoTagger.registrationCategory(.outer, hasPhoto: false) == .outer)
    }

    @Test func categoryPickedBeforePhotoSurvivesAutoTagging() {
        let picked = GarmentAutoTagSelection(category: .bottoms, colorNames: [], categoryEditCount: 1)
        let tag = GarmentTag(category: .tops, colorNames: ["ホワイト"])
        let result = GarmentAutoTagger.apply(tag, to: picked, baseline: picked)
        #expect(result.category == .bottoms)
        #expect(result.appliedCategory == nil)
        #expect(result.appliedColorNames == ["ホワイト"])
    }

    @Test func colorsPickedOrClearedBeforePhotoSurviveAutoTagging() {
        let tag = GarmentTag(category: .outer, colorNames: ["ホワイト"])
        let picked = GarmentAutoTagSelection(category: nil, colorNames: ["ブラック"], colorEditCount: 1)
        let cleared = GarmentAutoTagSelection(category: nil, colorNames: [], colorEditCount: 2)
        for selection in [picked, cleared] {
            let result = GarmentAutoTagger.apply(tag, to: selection, baseline: selection)
            #expect(result.colorNames == selection.colorNames)
            #expect(result.appliedColorNames.isEmpty)
            #expect(result.appliedCategory == .outer)
        }
    }

    @Test func applyPreservesManualCategoryAndColorSelectionDuringAutoTag() {
        let baseline = GarmentAutoTagSelection(category: nil, colorNames: [], categoryEditCount: 0, colorEditCount: 0)
        let incoming = GarmentTag(category: .tops, colorNames: ["ホワイト"])

        // Both category and colour picked manually while tagging runs.
        let bothManual = GarmentAutoTagSelection(
            category: .bottoms,
            colorNames: ["ブラック"],
            categoryEditCount: 1,
            colorEditCount: 1
        )
        let keepBoth = GarmentAutoTagger.apply(incoming, to: bothManual, baseline: baseline)
        #expect(keepBoth.category == .bottoms)
        #expect(keepBoth.colorNames == ["ブラック"])
        #expect(keepBoth.appliedCategory == nil)
        #expect(keepBoth.appliedColorNames.isEmpty)
        #expect(keepBoth.note == tr("選んだ種類と色をそのまま残しました。"))
        #expect(!keepBoth.note.contains(tr(ItemCategory.tops.rawValue)))
        #expect(!keepBoth.note.contains(tr("ホワイト")))

        // Category picked manually -> only colour is auto-filled and written to note.
        let categoryManual = GarmentAutoTagSelection(
            category: .bottoms,
            colorNames: [],
            categoryEditCount: 1,
            colorEditCount: 0
        )
        let fillColorOnly = GarmentAutoTagger.apply(incoming, to: categoryManual, baseline: baseline)
        #expect(fillColorOnly.category == .bottoms)
        #expect(fillColorOnly.colorNames == ["ホワイト"])
        #expect(fillColorOnly.appliedCategory == nil)
        #expect(fillColorOnly.appliedColorNames == ["ホワイト"])
        #expect(fillColorOnly.note == tr("写真から %@ を入れました。ちがう時は下のチップで直せます。", tr("ホワイト")))
        #expect(!fillColorOnly.note.contains(tr(ItemCategory.tops.rawValue)))

        // Colour picked manually -> only category is auto-filled and written to note.
        let colorManual = GarmentAutoTagSelection(
            category: nil,
            colorNames: ["ブラック"],
            categoryEditCount: 0,
            colorEditCount: 1
        )
        let outerIncoming = GarmentTag(category: .outer, colorNames: ["ホワイト"])
        let fillCategoryOnly = GarmentAutoTagger.apply(outerIncoming, to: colorManual, baseline: baseline)
        #expect(fillCategoryOnly.category == .outer)
        #expect(fillCategoryOnly.colorNames == ["ブラック"])
        #expect(fillCategoryOnly.appliedCategory == .outer)
        #expect(fillCategoryOnly.appliedColorNames.isEmpty)
        #expect(fillCategoryOnly.note == tr("写真から %@ を入れました。ちがう時は下のチップで直せます。", tr(ItemCategory.outer.rawValue)))
        #expect(!fillCategoryOnly.note.contains(tr("ホワイト")))

        // Explicit manual re-tap of the same category as baseline still blocks overwrite.
        let sameValueBaseline = GarmentAutoTagSelection(
            category: .tops,
            colorNames: ["ホワイト"],
            categoryEditCount: 0,
            colorEditCount: 0
        )
        let retappedTops = GarmentAutoTagSelection(
            category: .tops,
            colorNames: ["ホワイト"],
            categoryEditCount: 1,
            colorEditCount: 0
        )
        let keepRetapped = GarmentAutoTagger.apply(
            GarmentTag(category: .outer, colorNames: ["ブラック"]),
            to: retappedTops,
            baseline: sameValueBaseline
        )
        #expect(keepRetapped.category == .tops)
        #expect(keepRetapped.appliedCategory == nil)
        #expect(keepRetapped.colorNames == ["ブラック"])
        #expect(keepRetapped.appliedColorNames == ["ブラック"])

        // Untouched baseline receives both category and colours.
        let fillBoth = GarmentAutoTagger.apply(
            GarmentTag(category: .outer, colorNames: ["ネイビー", "ホワイト"]),
            to: baseline,
            baseline: baseline
        )
        #expect(fillBoth.category == .outer)
        #expect(fillBoth.colorNames == ["ネイビー", "ホワイト"])
        #expect(fillBoth.appliedCategory == .outer)
        #expect(fillBoth.appliedColorNames == ["ネイビー", "ホワイト"])
        let sep = tr("・")
        let expectedSummary = [tr(ItemCategory.outer.rawValue), [tr("ネイビー"), tr("ホワイト")].joined(separator: sep)].joined(separator: sep)
        #expect(fillBoth.note == tr("写真から %@ を入れました。ちがう時は下のチップで直せます。", expectedSummary))

        // Completely unreadable tag leaves both empty and asks user to choose.
        let unreadable = GarmentAutoTagger.apply(nil, to: baseline, baseline: baseline)
        #expect(unreadable.category == nil)
        #expect(unreadable.colorNames.isEmpty)
        #expect(unreadable.note == tr("写真から種類と色を読めませんでした。下のチップで選んでください。"))
    }

    @MainActor @Test func paletteMatchesClosetItemColors() {
        #expect(GarmentAutoTagger.palette.count == ClosetItem.paletteHex.count)
        for color in GarmentAutoTagger.palette {
            #expect(ClosetItem.paletteHex[color.name]?.lowercased() == color.hex.lowercased())
            let index = GarmentAutoTagger.nearestPaletteIndex(r: Int(color.r), g: Int(color.g), b: Int(color.b))
            #expect(GarmentAutoTagger.palette[index].name == color.name)
        }
    }

    @Test func whiteGarmentMapsToWhite() {
        let white = Array(repeating: (r: 248, g: 248, b: 246), count: 100)
        let backgroundTraces = Array(repeating: (r: 196, g: 176, b: 147), count: 4)
        #expect(GarmentAutoTagger.dominantColorNames(rgbSamples: white + backgroundTraces) == ["ホワイト"])
    }

    @Test func wardrobeColorsAreRecognized() {
        let black = Array(repeating: (r: 31, g: 26, b: 23), count: 95)
        let whiteNoise = Array(repeating: (r: 248, g: 248, b: 246), count: 5)
        #expect(GarmentAutoTagger.dominantColorNames(rgbSamples: black + whiteNoise) == ["ブラック"])

        let navy = Array(repeating: (r: 42, g: 52, b: 80), count: 60)
        let cream = Array(repeating: (r: 245, g: 241, b: 234), count: 40)
        #expect(GarmentAutoTagger.dominantColorNames(rgbSamples: navy + cream) == ["ネイビー", "ホワイト"])
    }

    @Test func visionTaxonomyCoversClosetCategories() throws {
        let request = VNClassifyImageRequest()
        let identifiers = try request.supportedIdentifiers()
        var found = Set<String>()
        for identifier in identifiers {
            if let category = GarmentAutoTagger.category(forIdentifier: identifier) {
                found.insert(category.rawValue)
            }
        }
        for category in [ItemCategory.tops, .bottoms, .outer, .dress, .shoes, .bag, .accessory] {
            #expect(found.contains(category.rawValue))
        }
    }
}
