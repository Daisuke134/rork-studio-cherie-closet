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

    init() {
        self.hasOnboarded = false
        self.ownerName = ""
        self.declutterMonthsThreshold = 24
        self.notificationsEnabled = true
        self.notificationPermissionAsked = false
    }
}
