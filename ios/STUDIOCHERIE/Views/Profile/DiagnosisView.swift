//
//  DiagnosisView.swift
//  シェリーメソッド診断（骨格＋ベースカラー）質問フロー v1
//  Issue #45 / 2026-12-26 LINE要望。結果は目安として提示する。
//

import SwiftUI

struct DiagnosisView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var boneAnswers: [Int] = []
    @State private var colorAnswers: [Int] = []
    @State private var bright: Bool? = nil

    private var boneCount: Int { DiagnosisEngine.boneQuestions.count }
    private var colorCount: Int { DiagnosisEngine.colorQuestions.count }
    private var totalSteps: Int { boneCount + colorCount + 1 }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        EditorialHeader(
                            kicker: "CHERIE METHOD",
                            title: tr("シェリーメソッド診断"),
                            subtitle: tr("骨格とベースカラーから、似合う服の目安をお伝えします。")
                        )

                        if step < totalSteps {
                            progressBar
                            questionBlock
                        } else {
                            resultBlock
                        }
                        Spacer().frame(height: 60)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private var progressBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("%@ / %@", String(step + 1), String(totalSteps)))
                .font(.gothic(10))
                .foregroundStyle(Theme.inkMute)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.hairline.opacity(0.4)).frame(height: 4)
                    Capsule().fill(Theme.gold)
                        .frame(width: geo.size.width * CGFloat(step + 1) / CGFloat(totalSteps), height: 4)
                }
            }
            .frame(height: 4)
        }
    }

    @ViewBuilder
    private var questionBlock: some View {
        if step < boneCount {
            let q = DiagnosisEngine.boneQuestions[step]
            questionCard(kicker: "骨格診断", text: q.text, options: q.options) { idx in
                boneAnswers.append(idx)
                step += 1
            }
        } else if step < boneCount + colorCount {
            let q = DiagnosisEngine.colorQuestions[step - boneCount]
            questionCard(kicker: "ベースカラー診断", text: q.text, options: q.options) { idx in
                colorAnswers.append(idx)
                step += 1
            }
        } else {
            questionCard(
                kicker: "ベースカラー診断",
                text: DiagnosisEngine.brightnessQuestion,
                options: DiagnosisEngine.brightnessOptions
            ) { idx in
                bright = (idx == 0)
                step += 1
            }
        }
    }

    private func questionCard(kicker: String, text: String, options: [String],
                              onPick: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(tr(kicker))
                .font(.serifEditorial(10, weight: .medium))
                .tracking(3)
                .foregroundStyle(Theme.gold)
            Text(tr(text))
                .font(.mincho(20, weight: .bold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(options.enumerated()), id: \.offset) { idx, option in
                Button {
                    let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                    onPick(idx)
                } label: {
                    HStack {
                        Text(tr(option))
                            .font(.gothic(14))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.inkMute)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card)
                    .clipShape(.rect(cornerRadius: 4))
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Theme.hairline.opacity(0.6), lineWidth: 0.5)
                    }
                }
                .buttonStyle(.plain)
            }
            if step > 0 {
                Button("ひとつ戻る") {
                    step -= 1
                    if boneAnswers.count > min(step, boneCount) { boneAnswers.removeLast() }
                    else if colorAnswers.count > max(0, step - boneCount) { colorAnswers.removeLast() }
                    if step < totalSteps - 1 { bright = nil }
                }
                .font(.gothic(12))
                .foregroundStyle(Theme.inkMute)
            }
        }
    }

    private var resultBlock: some View {
        let bone = DiagnosisEngine.boneResult(answers: boneAnswers)
        let color = DiagnosisEngine.colorResult(answers: colorAnswers, bright: bright ?? true)
        return VStack(alignment: .leading, spacing: 20) {
            resultCard(
                kicker: "骨格タイプ（目安）",
                title: bone.rawValue,
                headline: tr(bone.headline),
                rows: [
                    ("似合う素材", tr(bone.fabrics)),
                    ("似合う形", tr(bone.shapes)),
                    ("控えめがおすすめ", tr(bone.avoid)),
                ]
            )
            resultCard(
                kicker: "似合うアイテム",
                title: "スカート・パンツの形",
                headline: tr(
                    "%@。パンツなら%@。色は%@がおすすめで、%@で仕上げると似合います。",
                    tr(bone.skirtItems), tr(bone.pantsItems), tr(color.colors), tr(color.metals)
                ),
                rows: [
                    ("スカート", tr(bone.skirtItems)),
                    ("パンツ", tr(bone.pantsItems)),
                    ("丈の目安", tr(bone.lengthGuide)),
                    ("素材", tr(bone.fabrics)),
                    ("色合わせ", tr("%@／%@", tr(color.colors), tr(color.metals))),
                    ("控えめがおすすめ", tr(bone.avoid)),
                ]
            )
            resultCard(
                kicker: "ベースカラー（目安）",
                title: color.rawValue,
                headline: tr(color.headline),
                rows: [
                    ("似合う色", tr(color.colors)),
                    ("アクセサリー", tr(color.metals)),
                ]
            )
            Text("※この診断は一般的な目安です。好きな服を着る楽しさが一番大切です。")
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
            Button {
                step = 0
                boneAnswers = []
                colorAnswers = []
                bright = nil
            } label: { Text("もう一度診断する") }
                .buttonStyle(InkButtonStyle(filled: false))
        }
    }

    private func resultCard(kicker: String, title: String, headline: String,
                            rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr(kicker))
                .font(.serifEditorial(10, weight: .medium))
                .tracking(3)
                .foregroundStyle(Theme.gold)
            Text(tr(title))
                .font(.mincho(30, weight: .bold))
                .foregroundStyle(Theme.ink)
            Text(headline)
                .font(.gothic(13))
                .foregroundStyle(Theme.inkSoft)
            ForEach(rows, id: \.0) { label, value in
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr(label))
                        .font(.gothic(10, weight: .semibold))
                        .foregroundStyle(Theme.gold)
                    Text(value)
                        .font(.gothic(13))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.gold.opacity(0.6), lineWidth: 0.5)
        }
    }
}
