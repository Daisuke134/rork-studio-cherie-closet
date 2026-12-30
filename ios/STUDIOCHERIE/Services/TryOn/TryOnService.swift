//
//  TryOnService.swift
//  Issue #1399 — request contract for FASHN Try-On v1.6.
//
//  Wire format is the provider's documented body
//  (https://docs.fashn.ai/api-reference/tryon-v1-6), so the relay is a thin
//  pass-through that only adds the key. Keeping one shape means the offline
//  contract test can assert the exact JSON this app sends.
//
//  Privacy defaults (docs.fashn.ai/api-overview/data-retention-privacy):
//    * images are sent as base64, so the provider's request record keeps a
//      `<base64>` placeholder and never a copy of the person's photo URL;
//    * return_base64 = true, so the output is available ~60 min, not 3 days;
//    * no retry loop stores the photo anywhere but the device.
//

import Foundation

enum TryOnGarmentCategory: String, CaseIterable {
    case tops
    case bottoms
    case onePieces = "one-pieces"

    /// v1.6 supports tops / bottoms / one-pieces. Shoes, bags and accessories
    /// are Try-On Max only, so they return nil and the UI says so honestly.
    static func map(_ category: ItemCategory) -> TryOnGarmentCategory? {
        switch category {
        case .tops, .outer: return .tops
        case .bottoms: return .bottoms
        case .dress: return .onePieces
        case .shoes, .bag, .accessory, .other: return nil
        }
    }
}

struct TryOnRequest {
    let personImage: Data
    let garmentImage: Data
    let category: TryOnGarmentCategory
}

struct TryOnResult {
    let imageData: Data
}

enum TryOnError: LocalizedError, Equatable {
    case missingBodyPhoto
    case missingGarment
    case unsupportedCategory
    case consentRequired
    case dailyLimitReached
    case invalidResponse
    case quotaExceeded
    case server(status: Int)
    case undecodableOutput

    var errorDescription: String? {
        switch self {
        case .missingBodyPhoto:
            tr("全身写真を登録してください。")
        case .missingGarment:
            tr("試着する服の写真がありません。")
        case .unsupportedCategory:
            tr("この種類のアイテムは試着に対応していません（トップス・ボトムス・ワンピースのみ）。")
        case .consentRequired:
            tr("試着の前に写真の取り扱いへの同意が必要です。")
        case .dailyLimitReached:
            tr("今日の試着回数の上限に達しました。また明日お試しください。")
        case .invalidResponse:
            tr("試着結果を取得できませんでした。")
        case .quotaExceeded:
            tr("ただいま混み合っています。少し時間をおいてお試しください。")
        case .server:
            tr("試着の生成に失敗しました。写真を変えてもう一度お試しください。")
        case .undecodableOutput:
            tr("試着画像を読み込めませんでした。")
        }
    }
}

/// Encodes exactly the provider's documented `POST /v1/run` body.
enum TryOnRequestBuilder {
    static let modelName = "tryon-v1.6"
    static let mode = "balanced"
    static let moderationLevel = "conservative"
    static let garmentPhotoType = "auto"
    static let outputFormat = "jpeg"

    struct Wire: Encodable {
        let modelName: String
        let inputs: Inputs

        enum CodingKeys: String, CodingKey {
            case modelName = "model_name"
            case inputs
        }

        struct Inputs: Encodable {
            let modelImage: String
            let garmentImage: String
            let category: String
            let mode: String
            let moderationLevel: String
            let garmentPhotoType: String
            let returnBase64: Bool
            let outputFormat: String
            let numSamples: Int

            enum CodingKeys: String, CodingKey {
                case modelImage = "model_image"
                case garmentImage = "garment_image"
                case category
                case mode
                case moderationLevel = "moderation_level"
                case garmentPhotoType = "garment_photo_type"
                case returnBase64 = "return_base64"
                case outputFormat = "output_format"
                case numSamples = "num_samples"
            }
        }
    }

    static func dataURI(_ data: Data, mimeType: String = "image/jpeg") -> String {
        "data:\(mimeType);base64,\(data.base64EncodedString())"
    }

    static func body(personImage: Data, garmentImage: Data, category: TryOnGarmentCategory) throws -> Data {
        guard !personImage.isEmpty else { throw TryOnError.missingBodyPhoto }
        guard !garmentImage.isEmpty else { throw TryOnError.missingGarment }
        let wire = Wire(
            modelName: modelName,
            inputs: Wire.Inputs(
                modelImage: dataURI(personImage),
                garmentImage: dataURI(garmentImage),
                category: category.rawValue,
                mode: mode,
                moderationLevel: moderationLevel,
                garmentPhotoType: garmentPhotoType,
                returnBase64: true,
                outputFormat: outputFormat,
                numSamples: 1
            )
        )
        return try JSONEncoder().encode(wire)
    }
}

protocol TryOnServicing {
    func generate(_ request: TryOnRequest) async throws -> TryOnResult
}

/// Relay response: `{ "image_base64": "data:image/jpeg;base64,…" }`.
struct TryOnResponseDTO: Decodable {
    let imageBase64: String

    enum CodingKeys: String, CodingKey {
        case imageBase64 = "image_base64"
    }

    func imageData() throws -> Data {
        let value: String
        if let comma = imageBase64.range(of: ";base64,") {
            value = String(imageBase64[comma.upperBound...])
        } else {
            value = imageBase64
        }
        guard let data = Data(base64Encoded: value), !data.isEmpty else {
            throw TryOnError.undecodableOutput
        }
        return data
    }
}
