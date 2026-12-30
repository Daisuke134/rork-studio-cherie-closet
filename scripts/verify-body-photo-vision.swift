import Foundation
import CoreGraphics
import Darwin
import ImageIO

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
        let data = try Data(contentsOf: inputURL)
        let estimate = try BodyPhotoAnalyzer.analyze(data)
        precondition(BoneType.allCases.contains(estimate.boneType), "Invalid bone type")
        precondition(!estimate.findings.isEmpty, "Expected at least one photo finding")
        let messages = estimate.findings.map(\.message)
        precondition(messages.allSatisfy { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }, "Empty finding message")

        // Corrupt bytes must fail with .invalidImage rather than silently guessing.
        var rejectedInvalid = false
        do {
            _ = try BodyPhotoAnalyzer.analyze(Data([0x01, 0x02, 0x03]))
        } catch BodyPhotoAnalyzer.AnalysisError.invalidImage {
            rejectedInvalid = true
        }
        precondition(rejectedInvalid, "Corrupt image bytes must throw AnalysisError.invalidImage")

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

        // Place the same fixture side by side to exercise multiple poses in one mask.
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let person = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let pair = CGContext(data: nil, width: person.width * 2, height: person.height,
                                   bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            fatalError("Could not prepare two-person fixture")
        }
        for x in [0, person.width] {
            pair.draw(person, in: CGRect(x: x, y: 0, width: person.width, height: person.height))
        }
        guard let twoPeople = pair.makeImage() else { fatalError("Missing two-person image") }
        do {
            _ = try BodyPhotoAnalyzer.analyze(cgImage: twoPeople)
            fatalError("Expected two people to be rejected")
        } catch BodyPhotoAnalyzer.AnalysisError.notFullBody {}

        print("PASS: production Vision body-photo analyzer bone=\(estimate.boneType.rawValue) usedSilhouette=\(estimate.usedSilhouette) findings=\(messages) blankRejected=true pairRejected=true")
    }
}
