import Foundation
import Testing
@testable import STUDIOCHERIE

@MainActor
struct OutfitLanguageTests {
    private func titles(_ idea: Inspiration, items: [ClosetItem] = []) -> [String] {
        OutfitSuggestionService.buySuggestions(for: items, inspiredBy: [idea]).map(\.title)
    }

    @Test func workStylesInTitlesNotesAndTags() {
        for idea in [Inspiration(title: "Elegant office look"), Inspiration(note: "A polished look for WORK."),
                     Inspiration(tags: ["Weekend chic"]), Inspiration(title: "きれいめ")] {
            #expect(titles(idea).filter { $0 == "きれいめパンプス" }.count == 1)
            #expect(!titles(idea, items: [ClosetItem(category: .shoes)]).contains("きれいめパンプス"))
        }
    }

    @Test func otherStylesAndWordBoundaries() {
        for s in ["minimal", "Simple", "Casual!", "シンプル"] {
            #expect(titles(Inspiration(title: s)).contains("上質なデニム"))
        }
        for s in ["dress", "Party", "date", "おでかけ"] {
            #expect(titles(Inspiration(note: s)).contains("華やかワンピース"))
        }
        for s in ["workout", "artwork", "address update", "simpleton", "jeanswear", "office365",
                  "dress shirt", "dress pants", "work out", "no jeans", "without denim", "not a dress"] {
            #expect(titles(Inspiration(title: s)).isEmpty)
        }
    }

    @Test func aPairOfJeansCountsInEitherLanguage() {
        for name in ["Blue JEANS", "Denim shorts", "デニム", "ジーンズ", "青Jeans"] {
            for idea in ["カジュアル", "casual"] {
                let pants = ClosetItem(category: .bottoms, subLabel: name)
                #expect(!titles(Inspiration(title: idea), items: [pants]).contains("上質なデニム"))
            }
        }
        let top = ClosetItem(category: .tops, subLabel: "Denim shirt")
        #expect(titles(Inspiration(title: "casual"), items: [top]).contains("上質なデニム"))
    }

    @Test func avoidDuplicateShoppingAdviceAndKeepBothLanguages() {
        let pants = ClosetItem(category: .bottoms, subLabel: "パンツ", memo: "Blue Jeans")
        #expect(!titles(Inspiration(tags: ["jeans"]), items: [pants]).contains("上質なデニム"))
        let combined = titles(Inspiration(tags: ["デニム office"]))
        #expect(combined.contains("上質なデニム"))
        #expect(combined.contains("きれいめパンプス"))
        #expect(!titles(Inspiration(note: "Casual but no jeans")).contains("上質なデニム"))
    }

    @Test func aliasesCountOnlyOnceAndDoNotOverwriteTheCloset() throws {
        let top = ClosetItem(category: .tops)
        let jeans = ClosetItem(category: .bottoms, subLabel: "Blue Jeans")
        let pants = ClosetItem(category: .bottoms, subLabel: "Chinos")
        let wardrobe = [top, pants, jeans]
        func best(_ idea: Inspiration) throws -> SuggestedOutfit {
            try #require(OutfitSuggestionService.suggest(
                from: wardrobe, inspiredBy: [idea], season: nil
            ).first)
        }
        let english = try best(Inspiration(title: "DENIM day"))
        let mixed = try best(Inspiration(title: "デニム", tags: ["Denim", "jeans"]))
        #expect(english.items.last?.id == jeans.id)
        #expect(english.score == mixed.score)
        #expect(!english.rationale.contains("デニム"))
        #expect(jeans.subLabel == "Blue Jeans")
    }

    @Test func notesAndExistingCustomTagsRemainUsable() throws {
        let plain = ClosetItem(category: .shoes)
        let pumps = ClosetItem(category: .shoes, memo: "for the office", status: .active)
        let custom = ClosetItem(category: .shoes, memo: "雲の柄")
        let clothes = [ClosetItem(category: .dress), plain, pumps, custom]
        let formal = OutfitSuggestionService.suggest(from: clothes, inspiredBy: [Inspiration(note: "オフィス")])
        let tags = OutfitSuggestionService.suggest(from: clothes, inspiredBy: [Inspiration(tags: ["雲の柄"])])
        #expect(formal.first?.items.last?.id == pumps.id)
        #expect(tags.first?.items.last?.id == custom.id)
    }
}
