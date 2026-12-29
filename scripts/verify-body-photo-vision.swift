import Foundation
import CoreGraphics
import CoreImage
import Darwin

// Compile with the app's Localization.swift, Diagnosis.swift, and BodyPhotoAnalyzer.swift
// so this probes the production on-device Vision body-pose + segmentation path on Mac.
@main
struct VerifyBodyPhotoVision {
    static func main() throws {
        guard CommandLine.arguments.count >= 2 else {
            fputs("Usage: verify-body-photo-vision <full-body-photo.jpg>\n", stderr)
            exit(2)
        }
        let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
        guard let ciImage = CIImage(contentsOf: inputURL, options: [.applyOrientationProperty: true]) else {
            fputs("FAIL: could not decode image at \(inputURL.path)\n", stderr)
            exit(1)
        }
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            fputs("FAIL: could not render CGImage for \(inputURL.path)\n", stderr)
            exit(1)
        }

        let estimate = try BodyPhotoAnalyzer.analyze(cgImage: cgImage)
        precondition(BoneType.allCases.contains(estimate.boneType), "Invalid bone type")
        precondition(!estimate.findings.isEmpty, "Expected at least one photo finding")
        let messages = estimate.findings.map(\.message)
        precondition(messages.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, "Empty finding message")

        // Blank white image must fail with .noPerson rather than inventing a body type.
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let blankCtx = CGContext(
            data: nil,
            width: 400,
            height: 600,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            fputs("FAIL: could not build blank CGContext\n", stderr)
            exit(1)
        }
        blankCtx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        blankCtx.fill(CGRect(x: 0, y: 0, width: 400, height: 600))
        guard let blankImage = blankCtx.makeImage() else {
            fputs("FAIL: could not build blank CGImage\n", stderr)
            exit(1)
        }
        var rejectedBlank = false
        do {
            _ = try BodyPhotoAnalyzer.analyze(cgImage: blankImage)
        } catch BodyPhotoAnalyzer.AnalysisError.noPerson {
            rejectedBlank = true
        }
        precondition(rejectedBlank, "Blank image must throw AnalysisError.noPerson")

        print("PASS: production Vision body-photo analyzer bone=\(estimate.boneType.rawValue) usedSilhouette=\(estimate.usedSilhouette) findings=\(messages) blankRejected=true")
    }
}
