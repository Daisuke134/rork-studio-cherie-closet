//
//  OutfitEnglishNotesTests.swift
//  STUDIOCHERIETests
//

import XCTest
import SwiftUI
import SwiftData
import Vision
@testable import STUDIOCHERIE

@MainActor
final class OutfitEnglishNotesTests: XCTestCase {

    private func buyTitles(_ inspiration: Inspiration, items: [ClosetItem] = []) -> [String] {
        let baseItems = items.isEmpty ? [ClosetItem(category: .tops)] : items
        return OutfitSuggestionService.buySuggestions(for: baseItems, inspiredBy: [inspiration]).map(\.title)
    }

    func testEnglishUnitSuite() throws {
        // 1. English notes ("elegant", "office", etc.) trigger the same buy suggestions as Japanese.
        XCTAssertTrue(buyTitles(Inspiration(note: "elegant")).contains("きれいめパンプス"))
        XCTAssertTrue(buyTitles(Inspiration(note: "office")).contains("きれいめパンプス"))
        XCTAssertTrue(buyTitles(Inspiration(title: "Elegant office look")).contains("きれいめパンプス"))
        XCTAssertTrue(buyTitles(Inspiration(note: "casual weekend")).contains("上質なデニム"))
        XCTAssertTrue(buyTitles(Inspiration(note: "party dress")).contains("華やかワンピース"))
        XCTAssertTrue(buyTitles(Inspiration(note: "refined classy")).contains("きれいめパンプス"))
        XCTAssertTrue(buyTitles(Inspiration(note: "chic smart")).contains("きれいめパンプス"))

        // 2. Compound false positives and negations do not trigger suggestions.
        for nonMatch in ["workout", "work out", "office365", "dress shirt", "dress code", "no jeans", "without denim", "not a dress"] {
            let titles = buyTitles(Inspiration(title: nonMatch))
            XCTAssertFalse(titles.contains("きれいめパンプス"), "Unexpected pumps for \(nonMatch)")
            XCTAssertFalse(titles.contains("上質なデニム"), "Unexpected denim for \(nonMatch)")
            XCTAssertFalse(titles.contains("華やかワンピース"), "Unexpected dress for \(nonMatch)")
        }

        // 3. Owning denim/jeans in English or Japanese prevents duplicate denim buy advice.
        for name in ["Blue JEANS", "Denim shorts", "デニム", "ジーンズ", "青Jeans"] {
            for idea in ["カジュアル", "casual"] {
                let pants = ClosetItem(category: .bottoms, subLabel: name)
                XCTAssertFalse(buyTitles(Inspiration(title: idea), items: [pants]).contains("上質なデニム"))
            }
        }
        let denimTop = ClosetItem(category: .tops, subLabel: "Denim shirt")
        XCTAssertTrue(buyTitles(Inspiration(title: "casual"), items: [denimTop]).contains("上質なデニム"))

        let memoJeans = ClosetItem(category: .bottoms, subLabel: "パンツ", memo: "Blue Jeans")
        XCTAssertFalse(buyTitles(Inspiration(tags: ["jeans"]), items: [memoJeans]).contains("上質なデニム"))
        XCTAssertFalse(buyTitles(Inspiration(note: "Casual but no jeans")).contains("上質なデニム"))

        // 4. Mixed-language tags trigger all matching styles.
        let mixedBuy = buyTitles(Inspiration(tags: ["デニム office"]))
        XCTAssertTrue(mixedBuy.contains("上質なデニム"))
        XCTAssertTrue(mixedBuy.contains("きれいめパンプス"))

        // 5. Aliases count only once (no double scoring) and never mutate saved tags or subLabel.
        let top = ClosetItem(category: .tops)
        let jeans = ClosetItem(category: .bottoms, subLabel: "Blue Jeans")
        let chinos = ClosetItem(category: .bottoms, subLabel: "Chinos")
        let wardrobe = [top, chinos, jeans]

        let englishDenim = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: wardrobe, inspiredBy: [Inspiration(title: "DENIM day")], season: nil
        ).first)
        let mixedDenim = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: wardrobe, inspiredBy: [Inspiration(title: "デニム", tags: ["Denim", "jeans"])], season: nil
        ).first)
        XCTAssertEqual(englishDenim.items.last?.id, jeans.id)
        XCTAssertEqual(englishDenim.score, mixedDenim.score, accuracy: 0.001)
        XCTAssertEqual(jeans.subLabel, "Blue Jeans")

        // 6. Closet item memo & subLabel match English and custom tags, and English tag does not duplicate rationale.
        let plainShoes = ClosetItem(category: .shoes, subLabel: "Sneakers")
        let officePumps = ClosetItem(category: .shoes, subLabel: "Pumps", memo: "for the office")
        let customShoes = ClosetItem(category: .shoes, subLabel: "Flats", memo: "雲の柄")
        let dress = ClosetItem(category: .dress, subLabel: "Black dress")
        let clothes = [dress, plainShoes, officePumps, customShoes]

        let formal = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: clothes, inspiredBy: [Inspiration(note: "オフィス")], season: nil
        ).first)
        XCTAssertEqual(formal.items.last?.id, officePumps.id)

        let custom = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: clothes, inspiredBy: [Inspiration(tags: ["雲の柄"])], season: nil
        ).first)
        XCTAssertEqual(custom.items.last?.id, customShoes.id)

        // 7. English rationale uses localized "Elegant" (single tag, deterministic) for English note/tag.
        XCTAssertEqual(tr("エレガント"), "Elegant")
        let elegantFromNote = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: [top, chinos], inspiredBy: [Inspiration(note: "elegant")], season: nil
        ).first)
        XCTAssertTrue(elegantFromNote.rationale.contains("Elegant"), "Got: \(elegantFromNote.rationale)")
        XCTAssertFalse(elegantFromNote.rationale.contains("エレガント"), "Got: \(elegantFromNote.rationale)")

        let elegantFromTag = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: [top, chinos], inspiredBy: [Inspiration(tags: ["elegant"])], season: nil
        ).first)
        XCTAssertEqual(elegantFromNote.rationale, elegantFromTag.rationale)

        // 8. Negation in note overrides positive style tag in both buy advice and outfit scoring/rationale.
        let negatedTagInspo = Inspiration(tags: ["デニム"], note: "no jeans")
        XCTAssertFalse(buyTitles(negatedTagInspo).contains("上質なデニム"))
        let baselineNoInspo = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: wardrobe, inspiredBy: [], season: nil
        ).first)
        let negatedDenimOutfit = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: wardrobe, inspiredBy: [negatedTagInspo], season: nil
        ).first)
        XCTAssertEqual(negatedDenimOutfit.score, baselineNoInspo.score, accuracy: 0.001)
        XCTAssertFalse(negatedDenimOutfit.rationale.contains("Denim"), "Got: \(negatedDenimOutfit.rationale)")
        XCTAssertFalse(negatedDenimOutfit.rationale.contains("デニム"), "Got: \(negatedDenimOutfit.rationale)")
    }

    func testEnglishElegantNoteScreenShowsElegant() async throws {
        XCTAssertEqual(tr("エレガント"), "Elegant")

        let container = try ModelContainer(
            for: STUDIOCHERIEApp.storeSchema,
            configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
        )
        let context = container.mainContext
        let top = ClosetItem(category: .tops, subLabel: "White blouse", colorName: "ホワイト", memo: "elegant")
        let bottom = ClosetItem(category: .bottoms, subLabel: "Black trousers", colorName: "ブラック", memo: "office")
        let shoes = ClosetItem(category: .shoes, subLabel: "Black pumps", colorName: "ブラック", memo: "elegant")
        let inspo = Inspiration(title: "Autumn look", note: "elegant")
        context.insert(top)
        context.insert(bottom)
        context.insert(shoes)
        context.insert(inspo)
        try context.save()

        let expected = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: [top, bottom, shoes], inspiredBy: [inspo], limit: 4
        ).first)
        print("EN_RATIONALE: \(expected.rationale)")
        XCTAssertTrue(expected.rationale.contains("Elegant"), "Expected Elegant in: \(expected.rationale)")
        XCTAssertFalse(expected.rationale.contains("エレガント"), "Unexpected Japanese in: \(expected.rationale)")

        let image = try await renderOutfitsScreen(container: container)
        let attachment = XCTAttachment(image: image)
        attachment.name = "en-elegant-rationale"
        attachment.lifetime = .keepAlways
        add(attachment)

        let ocrText = try recognizeText(in: image, languages: ["en-US"])
        print("EN_OCR: \(ocrText)")
        XCTAssertTrue(ocrText.contains("Elegant"), "OCR did not find Elegant on English screen: \(ocrText)")
    }

    func testJapaneseOutfitScreenMatchesBefore() async throws {
        XCTAssertEqual(tr("エレガント"), "エレガント")

        let container = try ModelContainer(
            for: STUDIOCHERIEApp.storeSchema,
            configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
        )
        let context = container.mainContext
        let top = ClosetItem(category: .tops, subLabel: "白ブラウス", colorName: "ホワイト", memo: "エレガント")
        let bottom = ClosetItem(category: .bottoms, subLabel: "黒パンツ", colorName: "ブラック", memo: "オフィス")
        let shoes = ClosetItem(category: .shoes, subLabel: "黒パンプス", colorName: "ブラック", memo: "エレガント")
        let inspo = Inspiration(title: "秋のコーデ", note: "エレガント")
        context.insert(top)
        context.insert(bottom)
        context.insert(shoes)
        context.insert(inspo)
        try context.save()

        let expected = try XCTUnwrap(OutfitSuggestionService.suggest(
            from: [top, bottom, shoes], inspiredBy: [inspo], limit: 4
        ).first)
        print("JA_RATIONALE: \(expected.rationale)")
        XCTAssertTrue(expected.rationale.hasPrefix("理想の「エレガント」に近い印象。"), "Got: \(expected.rationale)")

        let image = try await renderOutfitsScreen(container: container)
        let attachment = XCTAttachment(image: image)
        attachment.name = "ja-elegant-rationale"
        attachment.lifetime = .keepAlways
        add(attachment)

        let ocrText = try recognizeText(in: image, languages: ["ja-JP", "en-US"])
        print("JA_OCR: \(ocrText)")
        XCTAssertTrue(ocrText.contains("エレガント"), "OCR did not find エレガント on Japanese screen: \(ocrText)")
    }

    private func renderOutfitsScreen(container: ModelContainer) async throws -> UIImage {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        let window = try XCTUnwrap(windows.first(where: \.isKeyWindow) ?? windows.first)
        let originalRoot = window.rootViewController
        defer {
            window.rootViewController = originalRoot
            window.makeKeyAndVisible()
        }
        window.rootViewController = UIHostingController(
            rootView: OutfitsView()
                .modelContainer(container)
                .tint(Theme.ink)
                .preferredColorScheme(.light)
        )
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        try await Task.sleep(nanoseconds: 600_000_000)
        window.layoutIfNeeded()
        await Task.yield()

        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true))
        }
    }

    private func recognizeText(in image: UIImage, languages: [String]) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = languages
        try VNImageRequestHandler(cgImage: try XCTUnwrap(image.cgImage)).perform([request])
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: " | ")
    }
}
