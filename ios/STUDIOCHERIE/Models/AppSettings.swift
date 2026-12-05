//
//  AppSettings.swift
//

import Foundation
import SwiftData

@Model
final class AppSettings {
    var hasOnboarded: Bool = false
    var ownerName: String = ""
    var declutterMonthsThreshold: Int = 24
    var lastDeclutterCheckAt: Date?
    var notificationsEnabled: Bool = true
    var notificationPermissionAsked: Bool = false
    // Issue #1399 — photo try-on (free for now; pricing is an owner decision).
    @Attribute(.externalStorage) var tryOnBodyPhoto: Data?
    var tryOnConsentVersion: Int = 0
    var tryOnUsageDay: String = ""
    var tryOnUsageCount: Int = 0

    init() {
        self.hasOnboarded = false
        self.ownerName = ""
        self.declutterMonthsThreshold = 24
        self.notificationsEnabled = true
        self.notificationPermissionAsked = false
        self.tryOnBodyPhoto = nil
        self.tryOnConsentVersion = 0
        self.tryOnUsageDay = ""
        self.tryOnUsageCount = 0
    }
}
