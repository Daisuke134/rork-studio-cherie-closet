//
//  BodyPhotoTypeTests.swift
//  2026-12-29: 全身写真からの骨格タイプ目安（cherie-photo-type-1228）
//

import Foundation
import SwiftUI
import Testing
import UIKit
import Vision
import XCTest
@testable import STUDIOCHERIE

private final class BodyPhotoFixtureBundle {}

@Suite struct BodyPhotoTypeTests {
    @Test func visionPointsMustBeInsideTheImage() {
        for invalid in [CGFloat.nan, .infinity, -.infinity, -0.01, 1.01] {
            #expect(BodyPhotoAnalyzer.validatedPoint(CGPoint(x: invalid, y: 0.5)) == nil)
            #expect(BodyPhotoAnalyzer.validatedPoint(CGPoint(x: 0.5, y: invalid)) == nil)
        }
        for point in [CGPoint.zero, CGPoint(x: 0.5, y: 0.75), CGPoint(x: 1, y: 1)] {
            #expect(BodyPhotoAnalyzer.validatedPoint(point) == point)
        }
    }

    @Test func straightSignalsGiveStraight() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 1.07, legToHeight: 0.46, waistIndent: 0.90, usedSilhouette: true)
        )
        #expect(estimate.boneType == .straight)
        #expect(estimate.findings.contains(.shouldersWider(7)))
        #expect(estimate.findings.contains(.waistStraight))
        #expect(estimate.findings.contains(.legsShort(46)))
        #expect(estimate.usedSilhouette)
    }

    @Test func waveSignalsGiveWave() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 0.93, legToHeight: 0.48, waistIndent: 0.77, usedSilhouette: true)
        )
        #expect(estimate.boneType == .wave)
        #expect(estimate.findings.contains(.shouldersNarrower(7)))
        #expect(estimate.findings.contains(.waistDefined))
        #expect(!estimate.findings.contains(where: { if case .legsLong(_) = $0 { return true } else { return false } }))
    }

    @Test func naturalSignalsGiveNatural() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 1.12, legToHeight: 0.52, waistIndent: 0.86, usedSilhouette: true)
        )
        #expect(estimate.boneType == .natural)
        #expect(estimate.findings.contains(.shouldersWider(12)))
        #expect(estimate.findings.contains(.legsLong(52)))
    }

    @Test func worksWithoutSilhouette() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 0.92, legToHeight: 0.48, waistIndent: nil, usedSilhouette: false)
        )
        #expect(estimate.boneType == .wave)
        #expect(estimate.findings.contains(.shouldersNarrower(8)))
        #expect(!estimate.usedSilhouette)
    }

    @Test func evenShouldersAreReported() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 1.0, legToHeight: 0.48, waistIndent: nil, usedSilhouette: false)
        )
        #expect(estimate.findings.contains(.shouldersBalanced))
        #expect(!estimate.findings.isEmpty)
    }

    @Test func extremeSignalsStayDeterministic() {
        let first = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 5.0, legToHeight: 0.9, waistIndent: 5.0, usedSilhouette: true)
        )
        let second = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 5.0, legToHeight: 0.21, waistIndent: 0.2, usedSilhouette: true)
        )
        #expect(BoneType.allCases.contains(first.boneType))
        #expect(BoneType.allCases.contains(second.boneType))
        #expect(!first.findings.isEmpty)
        #expect(!second.findings.isEmpty)
    }

    @Test func everyFindingHasAReason() {
        let findings: [BodyPhotoFinding] = [
            .shouldersWider(7), .shouldersNarrower(6), .shouldersBalanced,
            .waistDefined, .waistStraight, .legsLong(52), .legsShort(45),
        ]
        for finding in findings {
            #expect(!finding.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    @Test func messagesAlwaysStateAGeneralGuide() {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 1.07, legToHeight: 0.46, waistIndent: 0.90, usedSilhouette: true)
        )
        let text = estimate.findings.map(\.message).joined(separator: "\n")
        #expect(!text.isEmpty)
        #expect(!text.contains("診断します"))
    }

    /// Public-domain NASA full-body standing fixture (Wikimedia Commons: Gordon Cooper posing in suit.jpg).
    /// iOS Simulator omits cnn_human_pose.espresso.weights (Vision Code 9); the same production
    /// BodyPhotoAnalyzer.analyze(cgImage:) is verified on Mac via scripts/verify-body-photo-vision.swift.
    #if targetEnvironment(simulator)
    @Test(.disabled("Vision body pose weights are absent in iOS Simulator (Code 9); run scripts/verify-body-photo-vision.swift on Mac."))
    #else
    @Test
    #endif
    func realFullBodyFixtureRunsOnDeviceVisionAndReturnsReasons() throws {
        let url = try #require(
            Bundle(for: BodyPhotoFixtureBundle.self).url(forResource: "full-body-sample", withExtension: "jpg")
        )
        let data = try Data(contentsOf: url)
        let estimate = try BodyPhotoAnalyzer.analyze(data)
        print("VISION_REAL_FIXTURE bone=\(estimate.boneType.rawValue) usedSilhouette=\(estimate.usedSilhouette) findings=\(estimate.findings.map(\.message))")
        #expect(BoneType.allCases.contains(estimate.boneType))
        #expect(!estimate.findings.isEmpty)
        #expect(estimate.findings.allSatisfy { !$0.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }

    @Test @MainActor func delayedPickerCallbackAfterConsentOffOrQuestionsIsIgnored() async {
        let flow = BodyPhotoFlowState()
        #expect(!flow.photoConsent)
        #expect(flow.stage == .intro)

        // Consent OFF: delayed PhotosPicker callback must not start work or write preview/error.
        let ignoredWhileOff = flow.loadPhoto(
            using: { Data([0x01, 0x02]) },
            normalize: { $0 }
        )
        #expect(ignoredWhileOff == nil)
        #expect(flow.photoPreviewData == nil)
        #expect(flow.photoError == nil)

        // Consent ON -> user switches to questions -> delayed PhotosPicker callback arrives.
        flow.setConsent(true)
        flow.enterQuestions()
        #expect(flow.stage == .questions)
        let ignoredInQuestions = flow.loadPhoto(
            using: { Data([0x03, 0x04]) },
            normalize: { $0 }
        )
        #expect(ignoredInQuestions == nil)
        #expect(flow.stage == .questions)
        #expect(flow.photoPreviewData == nil)
        #expect(flow.photoError == nil)
    }

    @Test @MainActor func slowPhotoLoadDoesNotWriteBackAfterConsentOffQuestionsReselectOrDisappear() async {
        // 1. Consent OFF while load is in flight (both success and error paths).
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            let gate = AsyncGate()
            let task = flow.loadPhoto(
                using: {
                    await gate.wait()
                    return Data([0xAA, 0xBB])
                },
                normalize: { $0 }
            )
            flow.setConsent(false)
            await gate.open()
            await task?.value
            #expect(flow.photoPreviewData == nil)
            #expect(flow.photoError == nil)
            #expect(flow.stage == .intro)
        }

        // 2. Slow load fails AFTER consent OFF -> error must not appear.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            let gate = AsyncGate()
            let task = flow.loadPhoto(
                using: {
                    await gate.wait()
                    throw BodyPhotoAnalyzer.AnalysisError.invalidImage
                },
                normalize: { $0 }
            )
            flow.setConsent(false)
            await gate.open()
            await task?.value
            #expect(flow.photoPreviewData == nil)
            #expect(flow.photoError == nil)
        }

        // 3. Re-selection replaces an earlier slow load so old bytes never win.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            let slowGate = AsyncGate()
            let first = flow.loadPhoto(
                using: {
                    await slowGate.wait()
                    return Data([0x01])
                },
                normalize: { $0 }
            )
            let second = flow.loadPhoto(
                using: { Data([0x02]) },
                normalize: { $0 }
            )
            await second?.value
            await slowGate.open()
            await first?.value
            #expect(flow.photoPreviewData == Data([0x02]))
            #expect(flow.photoError == nil)
        }

        // 4. Switching to questions or dismissing screen while load is in flight.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            let gate = AsyncGate()
            let task = flow.loadPhoto(
                using: {
                    await gate.wait()
                    return Data([0x09])
                },
                normalize: { $0 }
            )
            flow.enterQuestions()
            await gate.open()
            await task?.value
            #expect(flow.stage == .questions)
            #expect(flow.photoPreviewData == nil)
            #expect(flow.photoError == nil)
        }

        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            let gate = AsyncGate()
            let task = flow.loadPhoto(
                using: {
                    await gate.wait()
                    return Data([0x0A])
                },
                normalize: { $0 }
            )
            flow.handleDisappear()
            await gate.open()
            await task?.value
            #expect(flow.photoPreviewData == nil)
            #expect(flow.photoError == nil)
        }
    }

    @Test @MainActor func slowPhotoAnalyzeDoesNotOverwriteAfterConsentOffQuestionsReselectOrDisappear() async {
        let sampleEstimate = BodyPhotoEstimate(
            boneType: .straight,
            findings: [.shouldersWider(7)],
            usedSilhouette: true
        )

        // 1. Consent OFF while analyzing.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            flow.photoPreviewData = Data([0x10])
            let started = AsyncGate()
            let release = AsyncGate()
            let task = flow.analyzePhoto { _ in
                await started.open()
                await release.wait()
                return sampleEstimate
            }
            await started.wait()
            flow.setConsent(false)
            await release.open()
            await task?.value
            #expect(flow.stage == .intro)
            #expect(flow.photoEstimate == nil)
            #expect(flow.photoPreviewData == nil)
            #expect(flow.photoError == nil)
            #expect(!flow.isAnalyzingPhoto)
        }

        // 2. Switching to questions while analyzing (error path too).
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            flow.photoPreviewData = Data([0x11])
            let started = AsyncGate()
            let release = AsyncGate()
            let task = flow.analyzePhoto { _ in
                await started.open()
                await release.wait()
                throw BodyPhotoAnalyzer.AnalysisError.notFullBody
            }
            await started.wait()
            flow.enterQuestions()
            await release.open()
            await task?.value
            #expect(flow.stage == .questions)
            #expect(flow.photoEstimate == nil)
            #expect(flow.photoError == nil)
            #expect(!flow.isAnalyzingPhoto)
        }

        // 3. Screen disappears while analyzing.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            flow.photoPreviewData = Data([0x12])
            let started = AsyncGate()
            let release = AsyncGate()
            let task = flow.analyzePhoto { _ in
                await started.open()
                await release.wait()
                return sampleEstimate
            }
            await started.wait()
            flow.handleDisappear()
            await release.open()
            await task?.value
            #expect(flow.stage == .intro)
            #expect(flow.photoEstimate == nil)
            #expect(flow.photoError == nil)
            #expect(!flow.isAnalyzingPhoto)
        }

        // 4. Re-selecting another photo while analyzing cancels the old estimate.
        do {
            let flow = BodyPhotoFlowState()
            flow.setConsent(true)
            flow.photoPreviewData = Data([0x13])
            let started = AsyncGate()
            let release = AsyncGate()
            let analyzeTask = flow.analyzePhoto { _ in
                await started.open()
                await release.wait()
                return sampleEstimate
            }
            await started.wait()
            let reloadTask = flow.loadPhoto(
                using: { Data([0x14]) },
                normalize: { $0 }
            )
            await release.open()
            await analyzeTask?.value
            await reloadTask?.value
            #expect(flow.stage == .intro)
            #expect(flow.photoEstimate == nil)
            #expect(flow.photoPreviewData == Data([0x14]))
            #expect(!flow.isAnalyzingPhoto)
        }
    }

    @Test @MainActor func validPhotoConsentFlowProducesPhotoResult() async {
        let flow = BodyPhotoFlowState()
        flow.setConsent(true)
        let loadTask = flow.loadPhoto(
            using: { Data([0x42]) },
            normalize: { $0 }
        )
        await loadTask?.value
        #expect(flow.photoPreviewData == Data([0x42]))

        let expected = BodyPhotoEstimate(
            boneType: .wave,
            findings: [.shouldersNarrower(7), .waistDefined],
            usedSilhouette: true
        )
        let analyzeTask = flow.analyzePhoto { _ in expected }
        await analyzeTask?.value
        #expect(flow.stage == .photoResult)
        #expect(flow.photoEstimate == expected)
        #expect(!flow.isAnalyzingPhoto)
        #expect(flow.photoError == nil)
    }
}

@MainActor
final class BodyPhotoScreenTests: XCTestCase {
    func testDiagnosisIntroShowsConsentOffAndNoPhotoOption() async throws {
        let image = try await renderDiagnosisScreen(flow: BodyPhotoFlowState(), scrollToBottom: false)
        attach(image, named: "body-photo-intro")

        let ocrText = try recognizeText(in: image, languages: ["ja-JP", "en-US"])
        let compactIntro = compactOCR(ocrText)
        print("BODY_PHOTO_INTRO_OCR: \(ocrText)")
        XCTAssertTrue(compactIntro.contains("この端末だけで写真を使う"), "Missing consent label: \(ocrText)")
        XCTAssertTrue(compactIntro.contains("質問に答える"), "Missing no-photo button: \(ocrText)")
        XCTAssertTrue(compactIntro.contains("医療の判断ではありません"), "Missing non-medical note: \(ocrText)")
        XCTAssertFalse(compactIntro.contains("全身の写真を選ぶ"), "Photo picker button must stay hidden while consent is OFF: \(ocrText)")
    }

    func testDiagnosisPhotoResultShowsTypeReasonsAndNonMedicalNotice() async throws {
        let estimate = BodyPhotoEstimator.estimate(
            BodyPhotoSignals(shoulderToHip: 1.07, legToHeight: 0.46, waistIndent: 0.90, usedSilhouette: true)
        )
        let flow = BodyPhotoFlowState()
        flow.setConsent(true)
        flow.photoEstimate = estimate
        flow.stage = .photoResult

        let topImage = try await renderDiagnosisScreen(flow: flow, scrollToBottom: false)
        attach(topImage, named: "body-photo-result-top")
        let topOCR = try recognizeText(in: topImage, languages: ["ja-JP", "en-US"])
        let compactTop = compactOCR(topOCR)
        print("BODY_PHOTO_RESULT_TOP_OCR: \(topOCR)")
        XCTAssertTrue(compactTop.contains("骨格タイプ"), "Missing result kicker: \(topOCR)")
        XCTAssertTrue(compactTop.contains("ストレート"), "Missing bone type: \(topOCR)")
        XCTAssertTrue(compactTop.contains("写真からの理由"), "Missing reason row: \(topOCR)")
        XCTAssertTrue(compactTop.contains("肩幅"), "Missing shoulder ratio reason: \(topOCR)")

        let bottomImage = try await renderDiagnosisScreen(flow: flow, scrollToBottom: true)
        attach(bottomImage, named: "body-photo-result-bottom")
        let bottomOCR = try recognizeText(in: bottomImage, languages: ["ja-JP", "en-US"])
        let compactBottom = compactOCR(bottomOCR)
        print("BODY_PHOTO_RESULT_BOTTOM_OCR: \(bottomOCR)")
        XCTAssertTrue(compactBottom.contains("医療の判断ではありません"), "Missing non-medical disclaimer: \(bottomOCR)")
        XCTAssertTrue(compactBottom.contains("質問に答えて"), "Missing follow-up questions button: \(bottomOCR)")
    }

    private func renderDiagnosisScreen(flow: BodyPhotoFlowState, scrollToBottom: Bool) async throws -> UIImage {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        let window = try XCTUnwrap(windows.first(where: \.isKeyWindow) ?? windows.first)
        let originalRoot = window.rootViewController
        defer {
            window.rootViewController = originalRoot
            window.makeKeyAndVisible()
        }
        window.rootViewController = UIHostingController(
            rootView: DiagnosisView(flow: flow)
                .tint(Theme.ink)
                .preferredColorScheme(.light)
        )
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        try await Task.sleep(nanoseconds: 500_000_000)
        window.layoutIfNeeded()

        if scrollToBottom, let scrollView = findScrollView(in: window) {
            let maxY = max(
                -scrollView.adjustedContentInset.top,
                scrollView.contentSize.height - scrollView.bounds.height + scrollView.adjustedContentInset.bottom
            )
            scrollView.setContentOffset(CGPoint(x: 0, y: maxY), animated: false)
            scrollView.layoutIfNeeded()
            try await Task.sleep(nanoseconds: 300_000_000)
            window.layoutIfNeeded()
        }
        await Task.yield()

        return UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true))
        }
    }

    private func findScrollView(in view: UIView) -> UIScrollView? {
        if let scrollView = view as? UIScrollView {
            return scrollView
        }
        for subview in view.subviews {
            if let found = findScrollView(in: subview) {
                return found
            }
        }
        return nil
    }

    private func attach(_ image: UIImage, named name: String) {
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func recognizeText(in image: UIImage, languages: [String]) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = languages
        try VNImageRequestHandler(cgImage: try XCTUnwrap(image.cgImage)).perform([request])
        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: " | ")
    }

    private func compactOCR(_ text: String) -> String {
        text
            .replacingOccurrences(of: " | ", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\u{3000}", with: "")
    }
}

private actor AsyncGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func open() {
        isOpen = true
        let pending = waiters
        waiters.removeAll()
        for continuation in pending {
            continuation.resume()
        }
    }
}
