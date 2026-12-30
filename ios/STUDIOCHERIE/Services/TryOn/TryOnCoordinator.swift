//
//  TryOnCoordinator.swift
//  Issue #1399 — state machine + the free "shipping every day" quota.
//
//  The quota here is the client's UX guard. The relay is the real limiter;
//  this just keeps a friendly "today is done" state so the feature cannot
//  surprise a user with a server 429.
//

import Foundation
import Observation

@MainActor
@Observable
final class TryOnCoordinator {
    /// Free try-ons per device per day while the feature is free (課金は未決).
    static let dailyFreeLimit = 3

    let configuration: TryOnConfiguration
    private let service: TryOnServicing
    private let calendar: Calendar

    var isGenerating = false
    var lastError: TryOnError?
    var result: Data?

    init(
        configuration: TryOnConfiguration,
        service: TryOnServicing? = nil,
        calendar: Calendar = .current
    ) {
        self.configuration = configuration
        self.service = service ?? ManagerTryOnClient(configuration: configuration)
        self.calendar = calendar
    }

    var isAvailable: Bool { configuration.isUsable }

    func generate(
        personImage: Data,
        garmentImage: Data,
        category: ItemCategory,
        consentGrantedVersion: Int?,
        usedToday: Int,
        onReset: () -> Void
    ) async {
        guard !isGenerating else { return }
        guard !personImage.isEmpty else { lastError = .missingBodyPhoto; return }
        guard !garmentImage.isEmpty else { lastError = .missingGarment; return }
        guard TryOnConsent.requiresConsent(grantedVersion: consentGrantedVersion) == false else {
            lastError = .consentRequired
            return
        }
        guard let mapped = TryOnGarmentCategory.map(category) else {
            lastError = .unsupportedCategory
            return
        }
        if usedToday >= Self.dailyFreeLimit {
            lastError = .dailyLimitReached
            return
        }
        isGenerating = true
        lastError = nil
        result = nil
        defer { isGenerating = false }
        do {
            let output = try await service.generate(
                TryOnRequest(personImage: personImage, garmentImage: garmentImage, category: mapped)
            )
            result = output.imageData
            onReset()
        } catch let error as TryOnError {
            lastError = error
        } catch {
            lastError = .server(status: -1)
        }
    }
}

/// One attempt counted per day, so the limit resets at local midnight.
struct TryOnUsage: Equatable {
    var dayKey: String
    var count: Int

    static func todayKey(now: Date = Date(), calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: now)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func usedToday(storedDay: String?, storedCount: Int, now: Date = Date(), calendar: Calendar = .current) -> Int {
        storedDay == todayKey(now: now, calendar: calendar) ? storedCount : 0
    }
}
