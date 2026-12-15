import Foundation
import ImageIO
import CoreImage

// Compile with the app's ForegroundExtractor.swift so this probes the production Vision path.
@main
struct VerifyForeground {
    static func main() throws {
        let input = URL(fileURLWithPath: CommandLine.arguments[1])
        let output = URL(fileURLWithPath: CommandLine.arguments[2])
        let source = CGImageSourceCreateWithURL(input as CFURL, nil)!
        let example = CGImageSourceCreateImageAtIndex(source, 0, nil)!
        let photo = example.cropping(to: CGRect(x: 40, y: 256, width: 755, height: 596))!
        let foreground = try ForegroundExtractor.extract(photo)!
        precondition(foreground.width < photo.width || foreground.height < photo.height, "Excess margins retained")
        let image = CIImage(cgImage: foreground)
        let white = CIImage(color: .white).cropped(to: image.extent)
        let composite = image.composited(over: white)
        let context = CIContext()
        var pixels = [UInt8](repeating: 0, count: 4)
        context.render(composite, toBitmap: &pixels, rowBytes: 4,
                       bounds: CGRect(x: 2, y: 2, width: 1, height: 1), format: .RGBA8,
                       colorSpace: CGColorSpaceCreateDeviceRGB())
        precondition(pixels[0] > 245 && pixels[1] > 245 && pixels[2] > 245, "Wood background was not removed")
        context.render(composite, toBitmap: &pixels, rowBytes: 4,
                       bounds: CGRect(x: image.extent.midX, y: image.extent.midY, width: 1, height: 1), format: .RGBA8,
                       colorSpace: CGColorSpaceCreateDeviceRGB())
        precondition(pixels[0] > 150 && Int(pixels[0]) > Int(pixels[2]) + 10, "Blouse color was not preserved")
        try context.writePNGRepresentation(of: composite, to: output, format: .RGBA8,
                                           colorSpace: CGColorSpaceCreateDeviceRGB())
        print("PASS: production Vision extractor removed wood background and preserved blouse color")
    }
}
