//
//  STUDIOCHERIETests.swift
//  STUDIOCHERIETests
//
//  Created by Rork on May 5, 2026.
//

import Testing
import SwiftUI
@testable import STUDIOCHERIE

struct STUDIOCHERIETests {

    @Test func compressedPhotoHasAtMost1400PixelsOnItsLongestSide() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 800), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1600, height: 800))
        }
        let output = try PhotoProcessor.process(try #require(image.jpegData(compressionQuality: 1)), removesBackground: false)
        let decoded = try #require(UIImage(data: output)?.cgImage)
        #expect(decoded.width <= 1400)
        #expect(decoded.height <= 1400)
    }

    @Test func transparentBackgroundBecomesWhiteAndPreservesForegroundColor() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 100, height: 100), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 25, y: 25, width: 50, height: 50))
        }
        let output = try PhotoProcessor.whiteBackgroundJPEG(image)
        let decoded = try #require(UIImage(data: output)?.cgImage)
        let corner = try pixel(decoded, x: 5, y: 5)
        #expect(corner[0] > 245 && corner[1] > 245 && corner[2] > 245)
        let center = try pixel(decoded, x: decoded.width / 2, y: decoded.height / 2)
        #expect(center[0] > 240 && center[1] < 15 && center[2] < 15)
    }

    @Test func invalidPhotoIsRejectedInsteadOfStored() {
        #expect(throws: PhotoProcessor.ProcessingError.self) {
            try PhotoProcessor.process(Data([1, 2, 3]), removesBackground: true)
        }
    }

    @Test func cameraOrientationIsAppliedBeforeForegroundDetection() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let source = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 40), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 80, height: 40))
        }
        let cameraPhoto = UIImage(cgImage: try #require(source.cgImage), scale: 1, orientation: .right)
        let normalized = PhotoProcessor.normalizedImage(cameraPhoto)
        #expect(normalized.imageOrientation == .up)
        #expect(normalized.cgImage?.width == 40)
        #expect(normalized.cgImage?.height == 80)
    }

    // iOS Simulator returns Vision Code 9 for this model; the same extractor is tested on the Mac GPU.
    #if targetEnvironment(simulator)
    @Test(.disabled("Vision foreground inference requires a supported device; run scripts/verify-foreground.swift on Mac."))
    #else
    @Test
    #endif
    func removesWoodBackgroundFromSingleBlousePhoto() throws {
        // Generated illustration fixture: isolate the left, unprocessed photo panel.
        let url = try #require(Bundle(for: PhotoFixtureBundle.self).url(forResource: "white-background-example", withExtension: "png"))
        let example = try #require(UIImage(contentsOfFile: url.path)?.cgImage)
        let source = try #require(example.cropping(to: CGRect(x: 40, y: 256, width: 755, height: 596)))
        let data = try #require(UIImage(cgImage: source).jpegData(compressionQuality: 1))
        let output = try PhotoProcessor.process(data, removesBackground: true)
        let result = try #require(UIImage(data: output)?.cgImage)
        let background = try pixel(result, x: 50, y: 50)
        #expect(background[0] > 245 && background[1] > 245 && background[2] > 245)
        let blouse = try pixel(result, x: result.width / 2, y: result.height / 2)
        #expect(blouse[0] > 150 && Int(blouse[0]) > Int(blouse[2]) + 10)
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(data: &bytes, width: 1, height: 1, bitsPerComponent: 8,
                                            bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: -x, y: -y, width: image.width, height: image.height))
        return bytes
    }

}

private final class PhotoFixtureBundle {}
