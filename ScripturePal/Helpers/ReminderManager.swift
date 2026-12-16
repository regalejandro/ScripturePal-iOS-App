//
//  ReminderManager.swift
//  ScripturePal
//
//  Owns notification permission and the pending reading reminders. Which
//  reminders to schedule is decided by `ReminderPlanner`; this type only talks
//  to UserNotifications. Used by both Settings and onboarding so the two
//  screens can't drift apart.
//

import Foundation
import Combine
import UserNotifications

@MainActor
final class ReminderManager: ObservableObject {

    static let shared = ReminderManager()

    @Published private(set) var authorization: UNAuthorizationStatus = .notDetermined

    private let center = UNUserNotificationCenter.current()

    private init() {}

    /// True when iOS will actually deliver our reminders.
    var canDeliver: Bool {
        switch authorization {
        case .authorized, .provisional, .ephemeral: return true
        default: return false
        }
    }

    func refreshAuthorization() async {
        authorization = await center.notificationSettings().authorizationStatus
    }

    /// Shows the system prompt the first time; returns whether reminders can be delivered.
    func requestAuthorization() async -> Bool {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        await refreshAuthorization()
        return canDeliver
    }

    /// Replaces every pending reminder with a fresh plan. Schedules nothing
    /// when permission is missing (e.g. revoked in iOS Settings).
    func rebuild(times: [ReminderTime], readToday: Bool) async {
        await removePending()
        await refreshAuthorization()
        guard canDeliver else { return }

        let plan = ReminderPlanner.plan(times: times, readToday: readToday)
        let calendar = Calendar.current
        for item in plan {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "ScripturePal")
            content.body = Self.message(at: item.messageIndex)
            content.sound = .default

            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
        }
    }

    func removeAll() {
        Task { await removePending() }
    }

    private func removePending() async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Rotating, generic copy: a message scheduled days ahead can't know the
    /// future streak, so none mention one.
    private static func message(at index: Int) -> String {
        switch index % ReminderPlanner.messageCount {
        case 0:  return String(localized: "Time for today's chapter.")
        case 1:  return String(localized: "A chapter is waiting for you.")
        case 2:  return String(localized: "Take a few minutes to read today.")
        default: return String(localized: "Keep your reading habit going.")
        }
    }
}
