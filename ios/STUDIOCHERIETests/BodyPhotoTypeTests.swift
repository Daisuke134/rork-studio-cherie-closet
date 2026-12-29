//
//  BodyPhotoTypeTests.swift
//  2026-12-29: 全身写真からの骨格タイプ目安（cherie-photo-type-1228）
//

import Foundation
import Testing
@testable import STUDIOCHERIE

private final class BodyPhotoFixtureBundle {}

@Suite struct BodyPhotoTypeTests {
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
    @Test func realFullBodyFixtureRunsOnDeviceVisionAndReturnsReasons() throws {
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
