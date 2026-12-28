//
//  NotificationService.swift
//  Feature 6: 断捨離の通知
//

import Foundation
import UserNotifications
import SwiftData

enum NotificationService {
    static func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
            return granted
        } catch {
            return false
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Schedules per-item declutter notifications for items that have crossed the threshold.
    /// Existing pending notifications are cleared and re-created so the schedule stays in sync.
    static func refreshDeclutterReminders(items: [ClosetItem], thresholdMonths: Int) async {
        let center = UNUserNotificationCenter.current()
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        // Clear previous declutter reminders
        let pending = await center.pendingNotificationRequests()
        let oldIds = pending
            .map(\.identifier)
            .filter { $0.hasPrefix("declutter-") }
        center.removePendingNotificationRequests(withIdentifiers: oldIds)

        let candidates = items.filter { item in
            item.status == .active && (item.monthsSinceLastUse ?? 0) >= thresholdMonths
        }
        guard !candidates.isEmpty else { return }

        // Roll up into one summary notification scheduled for tomorrow morning
        let content = UNMutableNotificationContent()
        content.title = tr("断捨離のお知らせ")
        if candidates.count == 1, let first = candidates.first {
            let label = first.subLabel.isEmpty ? tr(first.category.rawValue) : first.subLabel
            content.body = tr("「%@」は%@ヶ月以上着ていません。断捨離BOXに入れますか？", label, String(thresholdMonths))
        } else {
            content.body = tr("%@点のアイテムが%@ヶ月以上使われていません。確認しましょう。", String(candidates.count), String(thresholdMonths))
        }
        content.sound = .default

        var triggerDate = DateComponents()
        triggerDate.hour = 9
        triggerDate.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: true)
        let request = UNNotificationRequest(
            identifier: "declutter-summary",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }

    static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}
