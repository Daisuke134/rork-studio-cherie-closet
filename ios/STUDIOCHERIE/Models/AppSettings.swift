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

    init() {
        self.hasOnboarded = false
        self.ownerName = ""
        self.declutterMonthsThreshold = 24
    }
}
