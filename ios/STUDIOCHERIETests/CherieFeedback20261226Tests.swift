//
//  CherieFeedback20261226Tests.swift
//  2026-12-23〜26 LINE要望: 骨格・カラー診断 / メルカリ出品文 / お気に入りコーデ
//

import Foundation
import Testing
@testable import STUDIOCHERIE

@Suite struct CherieFeedback20261226Tests {

    // MARK: 骨格診断
    @Test func testBoneStraight() {
        #expect(DiagnosisEngine.boneResult(answers: [0, 0, 0, 0, 0, 0]) == .straight)
    }
    @Test func testBoneWave() {
        #expect(DiagnosisEngine.boneResult(answers: [1, 1, 1, 1, 1, 1]) == .wave)
    }
    @Test func testBoneNatural() {
        #expect(DiagnosisEngine.boneResult(answers: [2, 2, 2, 2, 2, 2]) == .natural)
    }
    @Test func testBoneMixedMajority() {
        #expect(DiagnosisEngine.boneResult(answers: [1, 1, 0, 1, 2, 1]) == .wave)
    }

    // MARK: 似合うアイテム提案（2026-12-28 ChieさんLINE要望）
    @Test func testItemProposalStraight() {
        #expect(BoneType.straight.skirtItems.contains("タイト"))
        #expect(BoneType.straight.pantsItems.contains("ストレート"))
    }
    @Test func testItemProposalWave() {
        #expect(BoneType.wave.skirtItems.contains("フレアー"))
        #expect(BoneType.wave.skirtItems.contains("ギャザー"))
        #expect(BoneType.wave.pantsItems.contains("ハイウエスト"))
    }
    @Test func testItemProposalNatural() {
        #expect(BoneType.natural.skirtItems.contains("ロング"))
        #expect(BoneType.natural.pantsItems.contains("ワイド"))
    }
    @Test func testItemProposalCombinesColor() {
        let s = BoneType.wave.itemProposal(color: .spring)
        #expect(s.contains("フレアー"))
        #expect(s.contains(ColorType.spring.colors))
    }

    // MARK: ベースカラー診断
    @Test func testColorSpring() {
        #expect(DiagnosisEngine.colorResult(answers: [0, 0, 0, 0], bright: true) == .spring)
    }
    @Test func testColorAutumn() {
        #expect(DiagnosisEngine.colorResult(answers: [0, 0, 1, 0], bright: false) == .autumn)
    }
    @Test func testColorSummer() {
        #expect(DiagnosisEngine.colorResult(answers: [1, 1, 1, 1], bright: true) == .summer)
    }
    @Test func testColorWinter() {
        #expect(DiagnosisEngine.colorResult(answers: [1, 1, 0, 1], bright: false) == .winter)
    }

    // MARK: メルカリ出品文
    @Test func testMercariDraftBasics() {
        let d = MercariListingGenerator.draft(
            category: .dress, subLabel: "花柄ワンピース", brand: "STUDIO CHERIE",
            colorNames: ["ピンク"], seasons: [.spring, .summer], memo: "一度だけ着ました", wearCount: 1
        )
        #expect(d.title.contains("花柄ワンピース"))
        #expect(d.title.count <= 40)
        #expect(d.description.contains("ピンク"))
        #expect(d.description.contains("一度だけ着ました"))
        #expect(d.suggestedPrice >= 300)
        #expect(d.suggestedPrice % 100 == 0)
    }
    @Test func testMercariTitleTruncatesTo40() {
        let long = String(repeating: "あ", count: 60)
        let d = MercariListingGenerator.draft(
            category: .tops, subLabel: long, brand: long,
            colorNames: [], seasons: [], memo: "", wearCount: 0
        )
        #expect(d.title.count <= 40)
    }
    @Test func testMercariWornItemCheaper() {
        let fresh = MercariListingGenerator.draft(
            category: .outer, subLabel: "コート", brand: "",
            colorNames: [], seasons: [], memo: "", wearCount: 0)
        let worn = MercariListingGenerator.draft(
            category: .outer, subLabel: "コート", brand: "",
            colorNames: [], seasons: [], memo: "", wearCount: 20)
        #expect(worn.suggestedPrice < fresh.suggestedPrice)
    }

    // MARK: お気に入りコーデ
    @Test func testOutfitFavoriteDefaultsFalse() {
        let outfit = Outfit(title: "テスト")
        #expect(!outfit.isFavorite)
        outfit.isFavorite = true
        #expect(outfit.isFavorite)
    }
}
