//
//  Diagnosis.swift
//  シェリーメソッド診断 v1（骨格＋ベースカラー、質問形式）
//  Issue #45 / 2026-12-20・21・26 LINE要望。
//  一般的な骨格診断（ストレート／ウェーブ／ナチュラル）と
//  パーソナルカラー（春／夏／秋／冬）の質問形式を踏襲する。
//  結果は断定ではなく「目安」として提示する。
//

import Foundation

enum BoneType: String, CaseIterable, Identifiable {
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

enum ColorType: String, CaseIterable, Identifiable {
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

struct DiagnosisQuestion: Identifiable {
    let id: Int
    let text: String
    /// 選択肢は3つ。各選択肢が骨格タイプへ1点入る（順序は options と対応）。
    let options: [String]
    let boneVotes: [BoneType]
}

struct ColorQuestion: Identifiable {
    let id: Int
    let text: String
    /// 選択肢は2つ（イエベ寄り／ブルベ寄り）。明るさは別質問で判定する。
    let options: [String]
    let warmVotes: [Bool]
}

enum DiagnosisEngine {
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
