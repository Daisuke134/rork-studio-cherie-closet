//
//  Diagnosis.swift
//  シェリーメソッド診断 v1（骨格＋ベースカラー、質問形式）
//  2026-12-29: 全身写真からの骨格タイプ目安と同意・競合制御を追加
//  Issue #45 / 2026-12-20・21・26 LINE要望。
//  一般的な骨格診断（ストレート／ウェーブ／ナチュラル）と
//  パーソナルカラー（春／夏／秋／冬）の質問形式を踏襲する。
//  結果は断定ではなく「目安」として提示する。
//

import Foundation
import Observation

nonisolated enum BoneType: String, CaseIterable, Identifiable, Sendable {
    case straight = "ストレート"
    case wave = "ウェーブ"
    case natural = "ナチュラル"
    var id: String { rawValue }

    var headline: String {
        switch self {
        case .straight: return "メリハリのある、凛とした印象"
        case .wave: return "やわらかく、女性らしい印象"
        case .natural: return "骨感のある、こなれた印象"
        }
    }
    var fabrics: String {
        switch self {
        case .straight: return "ハリのある素材（綿・麻・ウール、きれいめな織り）"
        case .wave: return "やわらかく薄い素材（シフォン・レース・とろみ素材）"
        case .natural: return "自然な風合いの素材（リネン・デニム・ざっくりニット）"
        }
    }
    var shapes: String {
        switch self {
        case .straight: return "シンプルでジャストサイズ。VネックやIラインで縦のラインを。"
        case .wave: return "ウエスト位置を高く、ふんわり広がるシルエット。首元は詰まった形も◎。"
        case .natural: return "ゆったり・ロング丈。重ね着や大きめシルエットでこなれ感を。"
        }
    }
    /// 骨格タイプから提案するスカートの形（2026-12-28 ChieさんLINE要望）
    var skirtItems: String {
        switch self {
        case .straight: return "タイトスカート、Iラインスカート（膝下〜ミモレ丈で縦のラインを）"
        case .wave: return "フレアースカート、ギャザースカート（ウエスト位置は高めに）"
        case .natural: return "ロングフレアースカート、ギャザースカート（たっぷりした丈とボリューム）"
        }
    }
    /// 骨格タイプから提案するパンツの形
    var pantsItems: String {
        switch self {
        case .straight: return "ストレートパンツ、センタープレスパンツ（ジャストサイズで）"
        case .wave: return "ハイウエストパンツ、テーパードパンツ（足首が見える丈）"
        case .natural: return "ワイドパンツ、バギーパンツ（ゆったりロング丈）"
        }
    }
    /// 丈の目安
    var lengthGuide: String {
        switch self {
        case .straight: return "膝下〜ミモレの長め丈で、縦のラインを強調"
        case .wave: return "ウエストを高く見せ、下半身は軽やかな丈感に"
        case .natural: return "ロング丈・大きめシルエットでこなれ感を"
        }
    }
    /// 骨格×カラーを合わせた提案文
    func itemProposal(color: ColorType) -> String {
        "\(skirtItems)。パンツなら\(pantsItems)。色は\(color.colors)がおすすめで、\(color.metals)で仕上げると似合います。"
    }
    var avoid: String {
        switch self {
        case .straight: return "装飾が多すぎるデザイン、だぼっとしたオーバーサイズ"
        case .wave: return "重く硬い素材、直線的すぎるデザイン"
        case .natural: return "小さくタイトなサイズ感、きっちりしすぎた形"
        }
    }
}

nonisolated enum ColorType: String, CaseIterable, Identifiable, Sendable {
    case spring = "イエベ春"
    case summer = "ブルベ夏"
    case autumn = "イエベ秋"
    case winter = "ブルベ冬"
    var id: String { rawValue }

    var headline: String {
        switch self {
        case .spring: return "明るく元気な、華やかな色が似合います"
        case .summer: return "やわらかく涼しげな色が似合います"
        case .autumn: return "深みのある、落ち着いた色が似合います"
        case .winter: return "はっきりした、鮮やかな色が似合います"
        }
    }
    var colors: String {
        switch self {
        case .spring: return "アイボリー、コーラルピンク、明るいベージュ、若草色"
        case .summer: return "ラベンダー、スモーキーピンク、グレー、淡いブルー"
        case .autumn: return "キャメル、カーキ、テラコッタ、深いブラウン"
        case .winter: return "真っ白、ブラック、ロイヤルブルー、鮮やかな赤"
        }
    }
    var metals: String {
        switch self {
        case .spring, .autumn: return "ゴールド系のアクセサリー"
        case .summer, .winter: return "シルバー系のアクセサリー"
        }
    }
}

nonisolated struct DiagnosisQuestion: Identifiable, Sendable {
    let id: Int
    let text: String
    /// 選択肢は3つ。各選択肢が骨格タイプへ1点入る（順序は options と対応）。
    let options: [String]
    let boneVotes: [BoneType]
}

nonisolated struct ColorQuestion: Identifiable, Sendable {
    let id: Int
    let text: String
    /// 選択肢は2つ（イエベ寄り／ブルベ寄り）。明るさは別質問で判定する。
    let options: [String]
    let warmVotes: [Bool]
}

nonisolated enum DiagnosisEngine {
    static let boneQuestions: [DiagnosisQuestion] = [
        .init(id: 0, text: "首の長さはどちらに近いですか？",
              options: ["短めで、首元が詰まって見える", "長めで、細く見える", "太さがあり、骨が目立つ"],
              boneVotes: [.straight, .wave, .natural]),
        .init(id: 1, text: "鎖骨はどう見えますか？",
              options: ["あまり目立たない", "細く、はっきり見える", "太く、しっかり見える"],
              boneVotes: [.straight, .wave, .natural]),
        .init(id: 2, text: "手首の形は？",
              options: ["丸みがある", "薄く平たい", "骨ばっていて太い"],
              boneVotes: [.straight, .wave, .natural]),
        .init(id: 3, text: "太りやすい場所は？",
              options: ["お腹・二の腕など上半身", "腰まわり・太ももなど下半身", "あまり太った感じがしない"],
              boneVotes: [.straight, .wave, .natural]),
        .init(id: 4, text: "肌の質感は？",
              options: ["ハリ・弾力がある", "やわらかく薄い", "ドライでマット"],
              boneVotes: [.straight, .wave, .natural]),
        .init(id: 5, text: "似合うと言われる服は？",
              options: ["シンプルできれいめな服", "ふんわり女性らしい服", "ゆったりカジュアルな服"],
              boneVotes: [.straight, .wave, .natural]),
    ]

    static let colorQuestions: [ColorQuestion] = [
        .init(id: 0, text: "手首の血管の色は？",
              options: ["緑っぽく見える", "青・紫っぽく見える"],
              warmVotes: [true, false]),
        .init(id: 1, text: "似合うアクセサリーは？",
              options: ["ゴールド", "シルバー"],
              warmVotes: [true, false]),
        .init(id: 2, text: "日焼けすると？",
              options: ["小麦色に焼ける", "赤くなって焼けにくい"],
              warmVotes: [true, false]),
        .init(id: 3, text: "白い服はどちらが似合いますか？",
              options: ["生成り・アイボリー", "真っ白"],
              warmVotes: [true, false]),
    ]

    /// 明るさ質問（明るい色が似合うか、深い色が似合うか）
    static let brightnessQuestion = "顔まわりはどちらが映えますか？"
    static let brightnessOptions = ["明るく淡い色", "深くはっきりした色"]

    static func boneResult(answers: [Int]) -> BoneType {
        var scores: [BoneType: Int] = [:]
        for (i, a) in answers.enumerated() where i < boneQuestions.count {
            let q = boneQuestions[i]
            guard q.boneVotes.indices.contains(a) else { continue }
            scores[q.boneVotes[a], default: 0] += 1
        }
        // 同点は宣言順（straight → wave → natural）で決定的に選ぶ
        return BoneType.allCases.max { (scores[$0] ?? 0) < (scores[$1] ?? 0) } ?? .straight
    }

    /// answers: colorQuestions への回答（0/1）、bright: 明るい色が似合うか
    static func colorResult(answers: [Int], bright: Bool) -> ColorType {
        var warm = 0
        var cool = 0
        for (i, a) in answers.enumerated() where i < colorQuestions.count {
            let q = colorQuestions[i]
            guard q.warmVotes.indices.contains(a) else { continue }
            if q.warmVotes[a] { warm += 1 } else { cool += 1 }
        }
        if warm >= cool {
            return bright ? .spring : .autumn
        } else {
            return bright ? .summer : .winter
        }
    }
}

/// 全身写真から測った比率。写真は端末内だけで読み取り、外には送らない。
nonisolated struct BodyPhotoSignals: Equatable, Sendable {
    let shoulderToHip: Double
    let legToHeight: Double
    let waistIndent: Double?
    let usedSilhouette: Bool
}

/// 写真から出た理由。数字は画面でローカライズして表示する。
nonisolated enum BodyPhotoFinding: Equatable, Sendable {
    case shouldersWider(Int)
    case shouldersNarrower(Int)
    case shouldersBalanced
    case waistDefined
    case waistStraight
    case legsLong(Int)
    case legsShort(Int)

    var message: String {
        switch self {
        case .shouldersWider(let percent):
            return tr("肩幅が腰幅より約%@広く写っています。", "\(percent)%")
        case .shouldersNarrower(let percent):
            return tr("肩幅が腰幅より約%@細く写っています。", "\(percent)%")
        case .shouldersBalanced:
            return tr("肩幅と腰幅はほぼ同じくらいに写っています。")
        case .waistDefined:
            return tr("ウエストのくびれがややはっきり見えます。")
        case .waistStraight:
            return tr("ウエストのくびれは控えめで、上半身が直線的に見えます。")
        case .legsLong(let percent):
            return tr("写真では腰から足首までの長さが首から足首までの約%@で、脚が長めに見えます。", "\(percent)%")
        case .legsShort(let percent):
            return tr("写真では腰から足首までの長さが首から足首までの約%@で、脚がコンパクトに見えます。", "\(percent)%")
        }
    }
}

nonisolated struct BodyPhotoEstimate: Equatable, Sendable {
    let boneType: BoneType
    let findings: [BodyPhotoFinding]
    let usedSilhouette: Bool
}

/// 写真1枚の比率を、一般的な骨格3タイプの目安へ近づける。断定ではない。
nonisolated enum BodyPhotoEstimator {
    private struct Prototype {
        let bone: BoneType
        let shoulderToHip: Double
        let waistIndent: Double
        let legToHeight: Double
    }

    private static let prototypes: [Prototype] = [
        .init(bone: .straight, shoulderToHip: 1.06, waistIndent: 0.88, legToHeight: 0.47),
        .init(bone: .wave, shoulderToHip: 0.94, waistIndent: 0.78, legToHeight: 0.48),
        .init(bone: .natural, shoulderToHip: 1.10, waistIndent: 0.86, legToHeight: 0.52),
    ]

    static func estimate(_ signals: BodyPhotoSignals) -> BodyPhotoEstimate {
        let shoulder = min(max(signals.shoulderToHip, 0.70), 1.45)
        let leg = min(max(signals.legToHeight, 0.30), 0.65)
        let waist = signals.waistIndent.map { min(max($0, 0.55), 1.05) }

        let scored: [(bone: BoneType, score: Double)] = prototypes.map { prototype in
            var distance = 2.4 * pow(shoulder - prototype.shoulderToHip, 2)
            distance += 2.6 * pow(leg - prototype.legToHeight, 2)
            if let waist {
                distance += 2.0 * pow(waist - prototype.waistIndent, 2)
            }
            return (prototype.bone, distance)
        }
        let best = scored.min { lhs, rhs in
            if abs(lhs.score - rhs.score) > 1e-9 { return lhs.score < rhs.score }
            return order(lhs.bone) < order(rhs.bone)
        }?.bone ?? .straight

        var findings: [BodyPhotoFinding] = []
        let shoulderDiff = max(1, Int((abs(shoulder - 1) * 100).rounded()))
        if shoulder >= 1.06 {
            findings.append(.shouldersWider(shoulderDiff))
        } else if shoulder <= 0.95 {
            findings.append(.shouldersNarrower(shoulderDiff))
        } else {
            findings.append(.shouldersBalanced)
        }
        if let waist {
            if waist <= 0.80 {
                findings.append(.waistDefined)
            } else if waist >= 0.87 {
                findings.append(.waistStraight)
            }
        }
        let legPercent = Int((leg * 100).rounded())
        if leg >= 0.50 {
            findings.append(.legsLong(legPercent))
        } else if leg <= 0.46 {
            findings.append(.legsShort(legPercent))
        }
        return BodyPhotoEstimate(
            boneType: best,
            findings: findings,
            usedSilhouette: signals.usedSilhouette && waist != nil
        )
    }

    private static func order(_ bone: BoneType) -> Int {
        BoneType.allCases.firstIndex(of: bone) ?? 0
    }
}

nonisolated enum DiagnosisStage: Equatable, Sendable {
    case intro
    case questions
    case photoResult
}

/// 診断画面の同意・写真読み込み・解析の世代管理。
/// 同意OFF、別写真選択、質問画面への遷移、画面離脱の後に届く遅延コールバックや
/// 古い非同期完了が写真・推定・エラー・画面遷移を書き戻さないようにする。
@MainActor
@Observable
final class BodyPhotoFlowState {
    var stage: DiagnosisStage = .intro
    var photoConsent: Bool = false
    var photoPreviewData: Data?
    var photoEstimate: BodyPhotoEstimate?
    var isAnalyzingPhoto: Bool = false
    var photoError: String?

    private(set) var generation: UInt64 = 0
    @ObservationIgnored private var photoTask: Task<Void, Never>?

    func isCurrent(_ token: UInt64) -> Bool {
        token == generation && photoConsent && stage == .intro
    }

    func invalidatePhotoWork(clearData: Bool) {
        generation &+= 1
        photoTask?.cancel()
        photoTask = nil
        isAnalyzingPhoto = false
        if clearData {
            photoPreviewData = nil
            photoEstimate = nil
            photoError = nil
        }
    }

    func setConsent(_ isOn: Bool) {
        photoConsent = isOn
        if !isOn {
            invalidatePhotoWork(clearData: true)
        }
    }

    func enterQuestions() {
        stage = .questions
        invalidatePhotoWork(clearData: true)
    }

    func resetToIntro(clearConsent: Bool) {
        stage = .intro
        if clearConsent {
            photoConsent = false
        }
        invalidatePhotoWork(clearData: true)
    }

    func handleDisappear() {
        invalidatePhotoWork(clearData: false)
    }

    @discardableResult
    func loadPhoto(
        using loader: @escaping @Sendable () async throws -> Data?,
        normalize: @escaping @Sendable (Data) -> Data?
    ) -> Task<Void, Never>? {
        guard photoConsent, stage == .intro else { return nil }
        invalidatePhotoWork(clearData: true)
        let token = generation
        let task = Task { @MainActor [weak self] in
            do {
                let loaded = try await loader()
                guard let self, !Task.isCancelled, self.isCurrent(token) else { return }
                guard let data = loaded else {
                    self.photoError = tr("写真を読み込めませんでした。別の写真を選んでください。")
                    return
                }
                let normalized = await Task.detached(priority: .userInitiated) {
                    normalize(data)
                }.value
                guard !Task.isCancelled, self.isCurrent(token) else { return }
                guard let normalized else {
                    self.photoError = tr("写真を読み込めませんでした。別の写真を選んでください。")
                    return
                }
                self.photoPreviewData = normalized
            } catch {
                guard let self, !Task.isCancelled, self.isCurrent(token) else { return }
                self.photoError = tr("写真を読み込めませんでした。別の写真を選んでください。")
            }
        }
        photoTask = task
        return task
    }

    @discardableResult
    func analyzePhoto(
        using analyzer: @escaping @Sendable (Data) async throws -> BodyPhotoEstimate = { data in
            try await Task.detached(priority: .userInitiated) {
                try BodyPhotoAnalyzer.analyze(data)
            }.value
        }
    ) -> Task<Void, Never>? {
        guard photoConsent, stage == .intro, let data = photoPreviewData else { return nil }
        invalidatePhotoWork(clearData: false)
        let token = generation
        isAnalyzingPhoto = true
        photoError = nil
        let task = Task { @MainActor [weak self] in
            defer {
                if let self, self.generation == token {
                    self.isAnalyzingPhoto = false
                }
            }
            do {
                let estimate = try await analyzer(data)
                guard let self, !Task.isCancelled, self.isCurrent(token) else { return }
                self.photoEstimate = estimate
                self.stage = .photoResult
            } catch BodyPhotoAnalyzer.AnalysisError.notFullBody {
                guard let self, !Task.isCancelled, self.isCurrent(token) else { return }
                self.photoError = tr("全身が写った写真からバランスを読み取れませんでした。質問に答えて診断できます。")
            } catch {
                guard let self, !Task.isCancelled, self.isCurrent(token) else { return }
                self.photoError = tr("写真から骨格の目安を読み取れませんでした。質問に答えて診断できます。")
            }
        }
        photoTask = task
        return task
    }
}
