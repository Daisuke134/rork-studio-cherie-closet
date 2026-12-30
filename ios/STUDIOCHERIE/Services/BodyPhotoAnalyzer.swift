//
//  BodyPhotoAnalyzer.swift
//  全身写真から肩・腰・脚の比率を端末内で測り、骨格タイプの目安を返す。
//  写真は外部へ送らない。医療の判断ではない。
//

import Foundation
import CoreGraphics
import CoreVideo
import Vision
#if canImport(UIKit)
import UIKit
#elseif canImport(CoreImage)
import CoreImage
#endif

nonisolated enum BodyPhotoAnalyzer {
    enum AnalysisError: Error, Equatable, Sendable {
        case invalidImage
        case noPerson
        case notFullBody
    }

    static func analyze(_ data: Data) throws -> BodyPhotoEstimate {
        #if canImport(UIKit)
        guard let image = UIImage(data: data) else { throw AnalysisError.invalidImage }
        let normalized = PhotoProcessor.normalizedImage(image)
        guard let cgImage = normalized.cgImage else { throw AnalysisError.invalidImage }
        #elseif canImport(CoreImage)
        guard let ciImage = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            throw AnalysisError.invalidImage
        }
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
            throw AnalysisError.invalidImage
        }
        #else
        throw AnalysisError.invalidImage
        #endif
        return try analyze(cgImage: cgImage)
    }

    static func analyze(cgImage: CGImage) throws -> BodyPhotoEstimate {
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])

        let poseRequest = VNDetectHumanBodyPoseRequest()
        try handler.perform([poseRequest])
        guard let poses = poseRequest.results, let observation = poses.first else { throw AnalysisError.noPerson }
        // The segmentation mask includes everyone in the frame.
        guard poses.count == 1 else { throw AnalysisError.notFullBody }
        guard let neck = point(observation, .neck),
              let leftShoulder = point(observation, .leftShoulder),
              let rightShoulder = point(observation, .rightShoulder),
              let leftHip = point(observation, .leftHip),
              let rightHip = point(observation, .rightHip),
              let leftAnkle = point(observation, .leftAnkle),
              let rightAnkle = point(observation, .rightAnkle) else {
            throw AnalysisError.notFullBody
        }

        let shoulderJointWidth = Double(abs(leftShoulder.x - rightShoulder.x))
        let hipJointWidth = Double(abs(leftHip.x - rightHip.x))
        guard shoulderJointWidth > 0.01, hipJointWidth > 0.01 else { throw AnalysisError.notFullBody }

        let shoulderY = (leftShoulder.y + rightShoulder.y) / 2
        let hipY = (leftHip.y + rightHip.y) / 2
        let ankleY = (leftAnkle.y + rightAnkle.y) / 2
        let bodyHeight = abs(neck.y - ankleY)
        guard bodyHeight > 0.20 else { throw AnalysisError.notFullBody }
        let legToHeight = Double(abs(hipY - ankleY) / bodyHeight)

        let maskRequest = VNGeneratePersonSegmentationRequest()
        maskRequest.qualityLevel = .accurate
        maskRequest.outputPixelFormat = kCVPixelFormatType_OneComponent8
        try? handler.perform([maskRequest])

        var shoulderWidth = shoulderJointWidth
        var hipWidth = hipJointWidth
        var waistIndent: Double?
        var usedSilhouette = false
        if let mask = maskRequest.results?.first?.pixelBuffer,
           let shoulderRow = rowWidth(mask, y: shoulderY),
           let hipRow = rowWidth(mask, y: hipY),
           shoulderRow > 0.02, hipRow > 0.02 {
            let waistYs: [CGFloat] = [0.25, 0.375, 0.5, 0.625, 0.75].map {
                shoulderY + (hipY - shoulderY) * CGFloat($0)
            }
            let waistRows = waistYs.compactMap { rowWidth(mask, y: $0) }
            let widest = max(shoulderRow, hipRow)
            if let narrowest = waistRows.min(), narrowest > 0.01, widest > 0.02 {
                shoulderWidth = shoulderRow
                hipWidth = hipRow
                waistIndent = narrowest / widest
                usedSilhouette = true
            }
        }

        let signals = BodyPhotoSignals(
            shoulderToHip: shoulderWidth / hipWidth,
            legToHeight: legToHeight,
            waistIndent: waistIndent,
            usedSilhouette: usedSilhouette
        )
        return BodyPhotoEstimator.estimate(signals)
    }

    private static func point(
        _ observation: VNHumanBodyPoseObservation,
        _ name: VNHumanBodyPoseObservation.JointName
    ) -> CGPoint? {
        guard let joint = try? observation.recognizedPoint(name), joint.confidence >= 0.3 else { return nil }
        return validatedPoint(joint.location)
    }

    static func validatedPoint(_ location: CGPoint) -> CGPoint? {
        guard (0...1).contains(location.x), (0...1).contains(location.y) else { return nil }
        return location
    }

    /// 人物マスクの1行の左右幅を、画像幅に対する割合で返す。
    private static func rowWidth(_ buffer: CVPixelBuffer, y: CGFloat) -> Double? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        guard width > 0, height > 0, let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let clampedY = min(max(y, 0), 1)
        let topY = Int(((1 - clampedY) * CGFloat(height - 1)).rounded())
        var left = width
        var right = -1
        for offset in -2...2 {
            let row = min(max(topY + offset, 0), height - 1)
            let pointer = base.advanced(by: row * rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width where pointer[x] > 128 {
                if x < left { left = x }
                if x > right { right = x }
            }
        }
        guard right >= left else { return nil }
        return Double(right - left + 1) / Double(width)
    }
}
