import UIKit
import Vision
import CoreImage

enum PhotoProcessor {
    enum ProcessingError: LocalizedError {
        case invalidImage, noSubject

        var errorDescription: String? {
            switch self {
            case .invalidImage:
                "写真を読み込めませんでした。別の写真を選んでください。"
            case .noSubject:
                "服を切り抜けませんでした。背景と色が異なる場所で、服を1点ずつ撮影してください。"
            }
        }
    }

    nonisolated static func process(_ data: Data, removesBackground: Bool) throws -> Data {
        guard let image = UIImage(data: data) else { throw ProcessingError.invalidImage }
        let normalized = normalizedImage(image)
        guard removesBackground else { return try whiteBackgroundJPEG(normalized) }

        guard let cgImage = normalized.cgImage else { throw ProcessingError.invalidImage }
        let handler = VNImageRequestHandler(cgImage: cgImage)
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            throw ProcessingError.noSubject
        }
        // shortcut: Vision extracts foreground objects, not clothing from a person; use single-item photos.
        let buffer = try observation.generateMaskedImage(ofInstances: observation.allInstances,
                                                         from: handler, croppedToInstancesExtent: false)
        let foreground = CIImage(cvPixelBuffer: buffer)
        guard let cutout = CIContext().createCGImage(foreground, from: foreground.extent) else {
            throw ProcessingError.noSubject
        }
        return try whiteBackgroundJPEG(UIImage(cgImage: cutout))
    }

    nonisolated static func normalizedImage(_ image: UIImage) -> UIImage {
        let scale = min(1, 1400 / max(image.size.width, image.size.height))
        let size = CGSize(width: max(1, (image.size.width * scale).rounded()),
                          height: max(1, (image.size.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    nonisolated static func whiteBackgroundJPEG(_ image: UIImage) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: image.size))
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        guard let data = rendered.jpegData(compressionQuality: 0.82) else {
            throw ProcessingError.invalidImage
        }
        return data
    }
}
