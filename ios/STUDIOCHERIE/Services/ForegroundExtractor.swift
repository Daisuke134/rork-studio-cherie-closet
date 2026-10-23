import Vision
import CoreImage

enum ForegroundExtractor {
    nonisolated static func extract(_ image: CGImage) throws -> CGImage? {
        let handler = VNImageRequestHandler(cgImage: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return nil }
        // shortcut: Vision extracts foreground objects, not clothing from a person; use single-item photos.
        let buffer = try observation.generateMaskedImage(ofInstances: observation.allInstances,
                                                         from: handler, croppedToInstancesExtent: false)
        let foreground = CIImage(cvPixelBuffer: buffer)
        return CIContext().createCGImage(foreground, from: foreground.extent)
    }
}
