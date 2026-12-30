//
//  TryOnTests.swift
//  Issue #1399 — offline contract tests (no network, no provider key).
//
//  Run in the macOS rail: xcodebuild test -scheme STUDIOCHERIE \
//    -destination 'platform=iOS Simulator,name=iPhone 16'
//

import Testing
import Foundation
@testable import STUDIOCHERIE

private enum Fixture {
    static let person = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])
    static let garment = Data([0xFF, 0xD8, 0xFF, 0xE1, 0x00, 0x11])
    static let jpegBase64 = "data:image/jpeg;base64," + Data([1, 2, 3, 4]).base64EncodedString()
}

@Suite
struct TryOnTests {

@Test func bodyMatchesDocumentedProviderShape() throws {
    let data = try TryOnRequestBuilder.body(
        personImage: Fixture.person, garmentImage: Fixture.garment, category: .tops
    )
    let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
    #expect(json["model_name"] as? String == "tryon-v1.6")
    let inputs = json["inputs"] as! [String: Any]
    #expect(inputs["category"] as? String == "tops")
    #expect(inputs["return_base64"] as? Bool == true)
    #expect(inputs["moderation_level"] as? String == "conservative")
    #expect(inputs["garment_photo_type"] as? String == "auto")
    #expect(inputs["output_format"] as? String == "jpeg")
    #expect(inputs["num_samples"] as? Int == 1)
    let modelImage = inputs["model_image"] as? String ?? ""
    #expect(modelImage.hasPrefix("data:image/jpeg;base64,"))
}

@Test func emptyImagesAreRejectedBeforeAnyNetworkCall() {
    #expect(throws: TryOnError.missingBodyPhoto) {
        _ = try TryOnRequestBuilder.body(personImage: Data(), garmentImage: Fixture.garment, category: .tops)
    }
    #expect(throws: TryOnError.missingGarment) {
        _ = try TryOnRequestBuilder.body(personImage: Fixture.person, garmentImage: Data(), category: .bottoms)
    }
}

@Test func categoryMappingMatchesV16Support() {
    #expect(TryOnGarmentCategory.map(.tops) == .tops)
    #expect(TryOnGarmentCategory.map(.outer) == .tops)
    #expect(TryOnGarmentCategory.map(.bottoms) == .bottoms)
    #expect(TryOnGarmentCategory.map(.dress) == .onePieces)
    #expect(TryOnGarmentCategory.map(.shoes) == nil)
    #expect(TryOnGarmentCategory.map(.bag) == nil)
    #expect(TryOnGarmentCategory.map(.accessory) == nil)
}

@Test func consentVersionGating() {
    #expect(TryOnConsent.requiresConsent(grantedVersion: nil))
    #expect(TryOnConsent.requiresConsent(grantedVersion: 0))
    #expect(!TryOnConsent.requiresConsent(grantedVersion: TryOnConsent.version))
}

@Test func dailyQuotaResetsAcrossMidnight() {
    let calendar = Calendar(identifier: .gregorian)
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let yesterday = TryOnUsage.todayKey(now: now.addingTimeInterval(-86_400), calendar: calendar)
    let today = TryOnUsage.todayKey(now: now, calendar: calendar)
    #expect(TryOnUsage.usedToday(storedDay: today, storedCount: 2, now: now, calendar: calendar) == 2)
    #expect(TryOnUsage.usedToday(storedDay: yesterday, storedCount: 3, now: now, calendar: calendar) == 0)
}

@Test func responseDecodesDataURI() throws {
    let json = "{\"image_base64\":\"\(Fixture.jpegBase64)\"}".data(using: .utf8)!
    let dto = try JSONDecoder().decode(TryOnResponseDTO.self, from: json)
    #expect(try dto.imageData() == Data([1, 2, 3, 4]))
}

@Test func disabledConfigurationIsUnusable() {
    #expect(!TryOnConfiguration.disabled.isUsable)
}

private final class StubService: TryOnServicing, @unchecked Sendable {
    var calls = 0
    var result: Result<TryOnResult, TryOnError>
    init(result: Result<TryOnResult, TryOnError>) { self.result = result }
    func generate(_ request: TryOnRequest) async throws -> TryOnResult {
        calls += 1
        return try result.get()
    }
}

@MainActor
@Test func coordinatorBlocksWithoutConsentAndNeverCallsService() async {
    let stub = StubService(result: .success(TryOnResult(imageData: Data([9]))))
    let coordinator = TryOnCoordinator(configuration: .disabled, service: stub)
    var resets = 0
    await coordinator.generate(
        personImage: Fixture.person, garmentImage: Fixture.garment,
        category: .tops, consentGrantedVersion: nil, usedToday: 0, onReset: { resets += 1 }
    )
    #expect(stub.calls == 0)
    #expect(coordinator.lastError == .consentRequired)
    #expect(resets == 0)
}

@MainActor
@Test func coordinatorBlocksUnsupportedCategory() async {
    let stub = StubService(result: .success(TryOnResult(imageData: Data([9]))))
    let coordinator = TryOnCoordinator(configuration: .disabled, service: stub)
    await coordinator.generate(
        personImage: Fixture.person, garmentImage: Fixture.garment,
        category: .shoes, consentGrantedVersion: TryOnConsent.version, usedToday: 0, onReset: {}
    )
    #expect(stub.calls == 0)
    #expect(coordinator.lastError == .unsupportedCategory)
}

@MainActor
@Test func coordinatorEnforcesDailyFreeLimit() async {
    let stub = StubService(result: .success(TryOnResult(imageData: Data([9]))))
    let coordinator = TryOnCoordinator(configuration: .disabled, service: stub)
    await coordinator.generate(
        personImage: Fixture.person, garmentImage: Fixture.garment,
        category: .tops, consentGrantedVersion: TryOnConsent.version,
        usedToday: TryOnCoordinator.dailyFreeLimit, onReset: {}
    )
    #expect(stub.calls == 0)
    #expect(coordinator.lastError == .dailyLimitReached)
}

@MainActor
@Test func coordinatorSurfacesQuotaErrorFromService() async {
    let stub = StubService(result: .failure(.quotaExceeded))
    let coordinator = TryOnCoordinator(configuration: .disabled, service: stub)
    await coordinator.generate(
        personImage: Fixture.person, garmentImage: Fixture.garment,
        category: .tops, consentGrantedVersion: TryOnConsent.version, usedToday: 0, onReset: {}
    )
    #expect(stub.calls == 1)
    #expect(coordinator.lastError == .quotaExceeded)
}

@MainActor
@Test func coordinatorCountsUsageAndReturnsResult() async {
    let stub = StubService(result: .success(TryOnResult(imageData: Data([7, 7]))))
    let coordinator = TryOnCoordinator(configuration: .disabled, service: stub)
    var resets = 0
    await coordinator.generate(
        personImage: Fixture.person, garmentImage: Fixture.garment,
        category: .tops, consentGrantedVersion: TryOnConsent.version, usedToday: 1, onReset: { resets += 1 }
    )
    #expect(coordinator.result == Data([7, 7]))
    #expect(resets == 1)
    #expect(coordinator.lastError == nil)
}
}
