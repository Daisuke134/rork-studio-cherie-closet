//
//  DiagnosisView.swift
//  シェリーメソッド診断（骨格＋ベースカラー）質問フロー v1
//  2026-12-29: 全身写真からの骨格タイプ目安を追加（任意・端末内だけで解析）
//  Issue #45 / 2026-12-26 LINE要望。結果は目安として提示する。
//  Design note (RULE ASTRYX-DESIGN exception): STUDIO CHERIE is Chie/Rie's separate
//  fashion app and uses its own BASE-shop-matched Theme tokens (Theme.ink/gold/card)
//  rather than Anicca's Astryx tokens.
//

import SwiftUI
import PhotosUI
import UIKit

struct DiagnosisView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var flow: BodyPhotoFlowState
    @State private var step = 0
    @State private var boneAnswers: [Int] = []
    @State private var colorAnswers: [Int] = []
    @State private var bright: Bool? = nil

    @State private var showPhotoPicker = false
    @State private var photoSelection: PhotosPickerItem?

    init() {
        _flow = State(initialValue: BodyPhotoFlowState())
    }

    init(flow: BodyPhotoFlowState) {
        _flow = State(initialValue: flow)
    }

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

                        switch flow.stage {
                        case .intro:
                            introBlock
                        case .questions:
                            if step < totalSteps {
                                progressBar
                                questionBlock
                            } else {
                                resultBlock
                            }
                        case .photoResult:
                            if let photoEstimate = flow.photoEstimate {
                                photoResultBlock(photoEstimate)
                            } else {
                                introBlock
                            }
                        }
                        Spacer().frame(height: 60)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        flow.handleDisappear()
                        dismiss()
                    }
                    .foregroundStyle(Theme.ink)
                }
            }
        }
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoSelection, matching: .images)
        .onChange(of: photoSelection) { _, newValue in
            guard let item = newValue else { return }
            photoSelection = nil
            _ = flow.loadPhoto(
                using: { try await item.loadTransferable(type: Data.self) },
                normalize: { data in
                    guard let image = UIImage(data: data) else { return nil }
                    let normalized = PhotoProcessor.normalizedImage(image)
                    return normalized.jpegData(compressionQuality: 0.9) ?? data
                }
            )
        }
        .onDisappear {
            showPhotoPicker = false
            photoSelection = nil
            flow.handleDisappear()
        }
    }

    private var consentBinding: Binding<Bool> {
        Binding(
            get: { flow.photoConsent },
            set: { isOn in
                if !isOn {
                    showPhotoPicker = false
                    photoSelection = nil
                }
                flow.setConsent(isOn)
            }
        )
    }

    private var introBlock: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("写真から骨格の目安（任意）"))
                    .font(.mincho(18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(tr("全身が写った写真から、骨格タイプの目安をお伝えします。写真はあなたが選んだ時だけ使います。選んだ写真はこの端末の中だけで読み取り、外には送りません。"))
                    .font(.gothic(12))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Toggle(isOn: consentBinding) {
                    Text(tr("この端末だけで写真を使う"))
                        .font(.gothic(13))
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.gold)
                .accessibilityIdentifier("photo-consent")
                if flow.photoConsent {
                    Text(tr("腕は体の横に下ろし、頭から足先まで写った写真がおすすめです。"))
                        .font(.gothic(11))
                        .foregroundStyle(Theme.inkMute)
                    Button {
                        showPhotoPicker = true
                    } label: {
                        Text(flow.photoPreviewData == nil ? tr("全身の写真を選ぶ") : tr("別の写真を選ぶ"))
                    }
                    .buttonStyle(InkButtonStyle(filled: false))
                    .accessibilityIdentifier("pick-body-photo")
                    if let photoPreviewData = flow.photoPreviewData,
                       let preview = UIImage(data: photoPreviewData) {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(.rect(cornerRadius: 4))
                            .accessibilityIdentifier("body-photo-preview")
                        Button {
                            _ = flow.analyzePhoto()
                        } label: {
                            Text(tr("この写真で骨格の目安を見る"))
                        }
                        .buttonStyle(InkButtonStyle())
                        .disabled(flow.isAnalyzingPhoto)
                        .accessibilityIdentifier("analyze-body-photo")
                        if flow.isAnalyzingPhoto {
                            HStack(spacing: 8) {
                                ProgressView().tint(Theme.ink)
                                Text(tr("写真から読み取っています…"))
                                    .font(.gothic(11))
                                    .foregroundStyle(Theme.inkSoft)
                            }
                        }
                    }
                }
                if let photoError = flow.photoError {
                    Text(photoError)
                        .font(.gothic(11))
                        .foregroundStyle(Theme.rose)
                        .fixedSize(horizontal: false, vertical: true)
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

            Button {
                showPhotoPicker = false
                photoSelection = nil
                resetQuestions()
                flow.enterQuestions()
            } label: {
                Text(tr("質問に答える（写真なしでOK）"))
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityIdentifier("start-question-diagnosis")

            Text(tr("※これは一般的な目安で、医療の判断ではありません。"))
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
        }
    }

    private func resetQuestions() {
        step = 0
        boneAnswers = []
        colorAnswers = []
        bright = nil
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
                resetQuestions()
                flow.resetToIntro(clearConsent: false)
            } label: {
                Text(tr("もう一度診断する"))
            }
            .buttonStyle(InkButtonStyle(filled: false))
        }
    }

    private func photoResultBlock(_ estimate: BodyPhotoEstimate) -> some View {
        let bone = estimate.boneType
        let reasons = estimate.findings
            .map { "・\($0.message)" }
            .joined(separator: "\n")
        return VStack(alignment: .leading, spacing: 20) {
            resultCard(
                kicker: "骨格タイプ（目安）",
                title: bone.rawValue,
                headline: tr(bone.headline),
                rows: [
                    ("写真からの理由", reasons),
                    ("似合う素材", tr(bone.fabrics)),
                    ("似合う形", tr(bone.shapes)),
                    ("控えめがおすすめ", tr(bone.avoid)),
                ]
            )
            resultCard(
                kicker: "似合うアイテム",
                title: "スカート・パンツの形",
                headline: tr("%@。パンツなら%@。", tr(bone.skirtItems), tr(bone.pantsItems)),
                rows: [
                    ("スカート", tr(bone.skirtItems)),
                    ("パンツ", tr(bone.pantsItems)),
                    ("丈の目安", tr(bone.lengthGuide)),
                ]
            )
            if !estimate.usedSilhouette {
                Text(tr("輪郭を読み取れなかったため、肩幅と腰幅の比と、首から足首までの長さに占める脚の割合から見た目安です。"))
                    .font(.gothic(11))
                    .foregroundStyle(Theme.inkMute)
            }
            Text(tr("※写真1枚から見た一般的な目安で、医療の判断ではありません。写り方や姿勢、服で変わります。着心地も大切にしてください。"))
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                showPhotoPicker = false
                photoSelection = nil
                resetQuestions()
                flow.enterQuestions()
            } label: {
                Text(tr("質問に答えて、色も見る"))
            }
            .buttonStyle(InkButtonStyle(filled: false))
            Button {
                showPhotoPicker = false
                photoSelection = nil
                flow.resetToIntro(clearConsent: true)
            } label: {
                Text(tr("写真を選び直す"))
            }
            .buttonStyle(InkButtonStyle(filled: false))
        }
        .accessibilityIdentifier("body-photo-result")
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
