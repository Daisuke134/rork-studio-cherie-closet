//
//  AppSettings.swift
//

import Foundation
import SwiftData

@Model
final class AppSettings {
    var hasOnboarded: Bool
    var ownerName: String
    var declutterMonthsThreshold: Int
    var lastDeclutterCheckAt: Date?
    var notificationsEnabled: Bool
    var notificationPermissionAsked: Bool

    init() {
        self.hasOnboarded = false
        self.ownerName = ""
        self.declutterMonthsThreshold = 24
        self.notificationsEnabled = true
        self.notificationPermissionAsked = false
    }
}
