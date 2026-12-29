import Foundation
import UIKit
import Vision
import CoreImage

nonisolated struct GarmentTag: Equatable, Sendable {
    let category: ItemCategory?
    let colorNames: [String]
}

nonisolated struct GarmentAutoTagSelection: Equatable, Sendable {
    var category: ItemCategory?
    var colorNames: [String]
    var categoryEditCount: Int = 0
    var colorEditCount: Int = 0
}

nonisolated struct GarmentAutoTagApplication: Equatable, Sendable {
    let category: ItemCategory?
    let colorNames: [String]
    let appliedCategory: ItemCategory?
    let appliedColorNames: [String]
    let note: String
}

/// Reads one garment photo on device: clothing type (Vision image classification)
/// and colour (pixels inside the detected garment). Nothing leaves the phone.
enum GarmentAutoTagger {
    nonisolated static let minimumCategoryConfidence: Float = 0.1

    nonisolated struct PaletteColor: Sendable {
        let name: String
        let hex: String
        let r: Double
        let g: Double
        let b: Double

        nonisolated init(_ name: String, _ hex: String) {
            self.name = name
            self.hex = hex
            let value = Int(hex.trimmingCharacters(in: CharacterSet(charactersIn: "#")), radix: 16) ?? 0
            self.r = Double((value >> 16) & 0xff)
            self.g = Double((value >> 8) & 0xff)
            self.b = Double(value & 0xff)
        }
    }

    nonisolated static let palette: [PaletteColor] = [
        PaletteColor("ホワイト", "#F5F1EA"),
        PaletteColor("ベージュ", "#D8C7AB"),
        PaletteColor("グレー", "#9C9892"),
        PaletteColor("ブラック", "#1F1A17"),
        PaletteColor("ネイビー", "#2A3450"),
        PaletteColor("ブラウン", "#6B4F33"),
        PaletteColor("カーキ", "#7A7A4F"),
        PaletteColor("レッド", "#9E3A35"),
        PaletteColor("ピンク", "#D8A8A0"),
        PaletteColor("ブルー", "#5C7B9C"),
        PaletteColor("グリーン", "#5F7A55"),
        PaletteColor("イエロー", "#D9B760"),
    ]

    nonisolated private static let tokenCategories: [String: ItemCategory] = [
        // トップス
        "shirt": .tops, "shirts": .tops, "tshirt": .tops, "tshirts": .tops,
        "tee": .tops, "tees": .tops, "blouse": .tops, "blouses": .tops,
        "sweater": .tops, "sweaters": .tops, "sweatshirt": .tops, "sweatshirts": .tops,
        "hoodie": .tops, "hoodies": .tops, "jersey": .tops, "jerseys": .tops,
        "top": .tops, "tops": .tops, "tank": .tops, "tanks": .tops,
        "polo": .tops, "polos": .tops, "turtleneck": .tops, "turtlenecks": .tops,
        "pullover": .tops, "pullovers": .tops, "jumper": .tops, "jumpers": .tops,
        "bodysuit": .tops, "camisole": .tops, "camisoles": .tops,
        "sweats": .tops, "uniform": .tops, "uniforms": .tops,
        // ボトムス
        "pants": .bottoms, "trousers": .bottoms, "jeans": .bottoms,
        "shorts": .bottoms, "skirt": .bottoms, "skirts": .bottoms,
        "leggings": .bottoms, "tights": .bottoms, "slacks": .bottoms,
        "chinos": .bottoms, "sweatpants": .bottoms, "joggers": .bottoms,
        "overalls": .bottoms, "culottes": .bottoms, "kilt": .bottoms,
        // アウター
        "jacket": .outer, "jackets": .outer, "coat": .outer, "coats": .outer,
        "blazer": .outer, "blazers": .outer, "parka": .outer, "parkas": .outer,
        "cardigan": .outer, "cardigans": .outer, "vest": .outer, "vests": .outer,
        "windbreaker": .outer, "windbreakers": .outer, "raincoat": .outer, "raincoats": .outer,
        "overcoat": .outer, "overcoats": .outer, "trench": .outer, "trenches": .outer,
        "cloak": .outer, "cloaks": .outer, "poncho": .outer, "ponchos": .outer,
        "cape": .outer, "capes": .outer, "bathrobe": .outer, "bathrobes": .outer,
        "suit": .outer, "suits": .outer, "tuxedo": .outer, "tuxedos": .outer,
        // ワンピース
        "dress": .dress, "dresses": .dress, "gown": .dress, "gowns": .dress,
        "kimono": .dress, "kimonos": .dress, "sari": .dress, "saree": .dress,
        "jumpsuit": .dress, "jumpsuits": .dress, "romper": .dress, "rompers": .dress,
        "robe": .dress, "robes": .dress, "leotard": .dress, "leotards": .dress,
        // シューズ
        "shoe": .shoes, "shoes": .shoes, "sneaker": .shoes, "sneakers": .shoes,
        "boot": .shoes, "boots": .shoes, "sandal": .shoes, "sandals": .shoes,
        "slipper": .shoes, "slippers": .shoes, "loafer": .shoes, "loafers": .shoes,
        "moccasin": .shoes, "moccasins": .shoes, "heel": .shoes, "heels": .shoes,
        "clog": .shoes, "clogs": .shoes, "footwear": .shoes,
        "skates": .shoes, "skate": .shoes,
        // バッグ
        "bag": .bag, "bags": .bag, "handbag": .bag, "handbags": .bag,
        "purse": .bag, "purses": .bag, "tote": .bag, "totes": .bag,
        "backpack": .bag, "backpacks": .bag, "suitcase": .bag, "suitcases": .bag,
        "luggage": .bag, "wallet": .bag, "wallets": .bag, "clutch": .bag,
        "briefcase": .bag, "briefcases": .bag, "pouch": .bag, "duffel": .bag,
        "rucksack": .bag,
        // アクセサリー
        "hat": .accessory, "hats": .accessory, "cap": .accessory, "caps": .accessory,
        "beanie": .accessory, "beret": .accessory, "sunhat": .accessory,
        "fedora": .accessory, "sombrero": .accessory,
        "scarf": .accessory, "scarves": .accessory, "necktie": .accessory,
        "tie": .accessory, "ties": .accessory, "belt": .accessory, "belts": .accessory,
        "glove": .accessory, "gloves": .accessory, "mitten": .accessory, "mittens": .accessory,
        "jewelry": .accessory, "jewellery": .accessory, "necklace": .accessory,
        "bracelet": .accessory, "earring": .accessory, "earrings": .accessory,
        "ring": .accessory, "rings": .accessory, "watch": .accessory, "watches": .accessory,
        "timepiece": .accessory, "sunglasses": .accessory, "eyeglasses": .accessory,
        "glasses": .accessory, "goggles": .accessory, "tiara": .accessory,
        "bowtie": .accessory, "umbrella": .accessory, "sock": .accessory, "socks": .accessory,
        "headband": .accessory, "headgear": .accessory, "helmet": .accessory,
        "helmets": .accessory, "earmuffs": .accessory, "mask": .accessory, "masks": .accessory,
    ]

    nonisolated static func tag(imageData: Data) -> GarmentTag? {
        guard let image = UIImage(data: imageData) else { return nil }
        let normalized = PhotoProcessor.normalizedImage(image)
        guard let cgImage = normalized.cgImage else { return nil }
        let category = classifyCategory(cgImage)
        let colors = extractColorNames(cgImage)
        guard category != nil || !colors.isEmpty else { return nil }
        return GarmentTag(category: category, colorNames: colors)
    }

    nonisolated static func registrationCategory(_ category: ItemCategory?, hasPhoto: Bool) -> ItemCategory? {
        hasPhoto ? category : (category ?? .tops)
    }

    nonisolated static func apply(
        _ tag: GarmentTag?,
        to current: GarmentAutoTagSelection,
        baseline was: GarmentAutoTagSelection,
        availableColors: Set<String> = Set(palette.map(\.name))
    ) -> GarmentAutoTagApplication {
        let canFillCategory = current.category == nil
            && current.categoryEditCount == was.categoryEditCount
        // A manual edit also includes clearing every selected color before choosing a photo.
        let canFillColors = current.colorEditCount == 0
            && current.colorNames == was.colorNames

        let detectedCategory = tag?.category
        let knownColors = (tag?.colorNames ?? []).filter { availableColors.contains($0) }

        let appliedCategory = canFillCategory ? detectedCategory : nil
        let appliedColors = canFillColors ? knownColors : []

        let nextCategory = appliedCategory ?? current.category
        let nextColorNames = appliedColors.isEmpty ? current.colorNames : appliedColors

        let separator = tr("・")
        var filled: [String] = []
        if let appliedCategory {
            filled.append(tr(appliedCategory.rawValue))
        }
        if !appliedColors.isEmpty {
            filled.append(appliedColors.map { tr($0) }.joined(separator: separator))
        }

        let needsCategoryPick = nextCategory == nil
        let needsColorPick = canFillColors && knownColors.isEmpty

        let note: String
        if !filled.isEmpty {
            let summary = filled.joined(separator: separator)
            if needsCategoryPick {
                note = tr("写真から %@ を入れました。種類は下のチップで選んでください。", summary)
            } else if needsColorPick {
                note = tr("写真から %@ を入れました。色は下のチップで選んでください。", summary)
            } else {
                note = tr("写真から %@ を入れました。ちがう時は下のチップで直せます。", summary)
            }
        } else if needsCategoryPick && needsColorPick {
            note = tr("写真から種類と色を読めませんでした。下のチップで選んでください。")
        } else if needsCategoryPick {
            note = tr("写真から種類を読めませんでした。下のチップで選んでください。")
        } else if needsColorPick {
            note = tr("写真から色を読めませんでした。下のチップで選んでください。")
        } else {
            note = tr("選んだ種類と色をそのまま残しました。")
        }

        return GarmentAutoTagApplication(
            category: nextCategory,
            colorNames: nextColorNames,
            appliedCategory: appliedCategory,
            appliedColorNames: appliedColors,
            note: note
        )
    }

    nonisolated static func category(matching observations: [(identifier: String, confidence: Float)]) -> ItemCategory? {
        var best: (category: ItemCategory, confidence: Float)?
        for observation in observations where observation.confidence >= minimumCategoryConfidence {
            guard let matched = category(forIdentifier: observation.identifier) else { continue }
            if let current = best {
                if observation.confidence > current.confidence {
                    best = (matched, observation.confidence)
                }
            } else {
                best = (matched, observation.confidence)
            }
        }
        return best?.category
    }

    nonisolated static func category(forIdentifier identifier: String) -> ItemCategory? {
        let tokens = identifier.lowercased().split {
            !($0.isLetter || $0.isNumber)
        }.map { String($0) }
        for token in tokens {
            if let category = tokenCategories[token] { return category }
        }
        return nil
    }

    nonisolated static func dominantColorNames(rgbSamples: [(r: Int, g: Int, b: Int)]) -> [String] {
        guard !rgbSamples.isEmpty else { return [] }
        var counts = [Int](repeating: 0, count: palette.count)
        for sample in rgbSamples {
            counts[nearestPaletteIndex(r: sample.r, g: sample.g, b: sample.b)] += 1
        }
        let order = counts.indices.sorted {
            counts[$0] == counts[$1] ? $0 < $1 : counts[$0] > counts[$1]
        }
        guard let first = order.first, counts[first] > 0 else { return [] }
        var names = [palette[first].name]
        if order.count > 1 {
            let second = order[1]
            let secondCount = Double(counts[second])
            if secondCount >= Double(counts[first]) * 0.40,
               secondCount >= Double(rgbSamples.count) * 0.15 {
                names.append(palette[second].name)
            }
        }
        return names
    }

    nonisolated static func nearestPaletteIndex(r: Int, g: Int, b: Int) -> Int {
        var best = 0
        var bestDistance = Double.greatestFiniteMagnitude
        let rf = Double(r), gf = Double(g), bf = Double(b)
        for (index, color) in palette.enumerated() {
            let meanRed = (rf + color.r) / 2
            let dr = rf - color.r
            let dg = gf - color.g
            let db = bf - color.b
            let distance = (2 + meanRed / 256) * dr * dr + 4 * dg * dg + (2 + (255 - meanRed) / 256) * db * db
            if distance < bestDistance {
                bestDistance = distance
                best = index
            }
        }
        return best
    }

    nonisolated private static func classifyCategory(_ cgImage: CGImage) -> ItemCategory? {
        let request = VNClassifyImageRequest()
        request.revision = VNClassifyImageRequestRevision2
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        let observations = (request.results ?? []).map {
            (identifier: $0.identifier, confidence: $0.confidence)
        }
        return category(matching: observations)
    }

    nonisolated private static func extractColorNames(_ cgImage: CGImage) -> [String] {
        if let masked = maskedForegroundImage(cgImage) {
            let samples = colorSamples(from: masked, usesAlpha: true)
            if samples.count >= 16 {
                let names = dominantColorNames(rgbSamples: samples)
                if !names.isEmpty { return names }
            }
        }
        let fallback = colorSamples(from: cgImage, usesAlpha: false)
        return dominantColorNames(rgbSamples: fallback)
    }

    nonisolated private static func maskedForegroundImage(_ cgImage: CGImage) -> CGImage? {
        let handler = VNImageRequestHandler(cgImage: cgImage)
        let request = VNGenerateForegroundInstanceMaskRequest()
        do {
            try handler.perform([request])
            guard let observation = request.results?.first,
                  !observation.allInstances.isEmpty else { return nil }
            let buffer = try observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: true
            )
            let ciImage = CIImage(cvPixelBuffer: buffer)
            return CIContext().createCGImage(ciImage, from: ciImage.extent)
        } catch {
            return nil
        }
    }

    nonisolated private static func colorSamples(from cgImage: CGImage, usesAlpha: Bool) -> [(r: Int, g: Int, b: Int)] {
        let side = 48
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return [] }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        func pixel(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
            let offset = (y * side + x) * 4
            return (Int(pixels[offset]), Int(pixels[offset + 1]), Int(pixels[offset + 2]))
        }

        if usesAlpha {
            var samples: [(r: Int, g: Int, b: Int)] = []
            samples.reserveCapacity(side * side)
            for index in stride(from: 0, to: pixels.count, by: 4) {
                let alphaByte = pixels[index + 3]
                guard alphaByte >= 64 else { continue }
                let alpha = max(Int(alphaByte), 1)
                let r = min(255, Int(pixels[index]) * 255 / alpha)
                let g = min(255, Int(pixels[index + 1]) * 255 / alpha)
                let b = min(255, Int(pixels[index + 2]) * 255 / alpha)
                samples.append((r: r, g: g, b: b))
            }
            return samples
        }

        let corners = [pixel(0, 0), pixel(side - 1, 0), pixel(0, side - 1), pixel(side - 1, side - 1)]
        let background = (
            r: corners.map { $0.r }.reduce(0, +) / corners.count,
            g: corners.map { $0.g }.reduce(0, +) / corners.count,
            b: corners.map { $0.b }.reduce(0, +) / corners.count
        )
        let spread = corners.map { corner in
            max(abs(corner.r - background.r), abs(corner.g - background.g), abs(corner.b - background.b))
        }.max() ?? 255

        let inset = side / 5
        var samples: [(r: Int, g: Int, b: Int)] = []
        for y in inset..<(side - inset) {
            for x in inset..<(side - inset) {
                let sample = pixel(x, y)
                if spread < 60 {
                    let dr = sample.r - background.r
                    let dg = sample.g - background.g
                    let db = sample.b - background.b
                    if dr * dr + dg * dg + db * db < 40 * 40 { continue }
                }
                samples.append(sample)
            }
        }
        if samples.count < 24 {
            samples = []
            for y in inset..<(side - inset) {
                for x in inset..<(side - inset) {
                    samples.append(pixel(x, y))
                }
            }
        }
        return samples
    }
}
