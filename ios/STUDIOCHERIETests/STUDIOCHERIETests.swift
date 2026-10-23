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
        let output = await PhotoPickerButton<Text>.compress(try #require(image.jpegData(compressionQuality: 1)))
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
        let output = await PhotoPickerButton<Text>.compress(try #require(image.pngData()))
        let decoded = try #require(UIImage(data: output)?.cgImage)
        let corner = try pixel(decoded, x: 5, y: 5)
        #expect(corner[0] > 245 && corner[1] > 245 && corner[2] > 245)
        let center = try pixel(decoded, x: decoded.width / 2, y: decoded.height / 2)
        #expect(center[0] > 240 && center[1] < 15 && center[2] < 15)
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
