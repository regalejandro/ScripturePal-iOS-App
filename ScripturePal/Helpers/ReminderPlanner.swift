//
//  ReminderPlanner.swift
//  ScripturePal
//
//  Decides which reminder notifications to schedule. Pure and Foundation
//  only so the rules can be checked without UserNotifications.
//
//  Reminders are scheduled one-shot for the next 14 days (not as a repeating
//  trigger) because a repeating one can't skip a day the user has already
//  read. The app rebuilds the whole set whenever it changes state, so once
//  today is read, today's reminders disappear.
//

import Foundation

struct ReminderTime: Codable, Equatable, Hashable {
    var hour: Int
    var minute: Int

    static let defaultEvening = ReminderTime(hour: 20, minute: 0)

    fileprivate var isValid: Bool { (0..<24).contains(hour) && (0..<60).contains(minute) }
}

struct PlannedReminder: Equatable {
    var id: String
    var fireDate: Date
    /// Index into the rotating set of localized messages.
    var messageIndex: Int
}

enum ReminderPlanner {

    /// iOS keeps at most 64 pending requests; 4 times x 14 days = 56 stays under it.
    static let maxTimes = 4
    static let horizonDays = 14
    static let messageCount = 4
    static let idPrefix = "reminder-"

    static func plan(times: [ReminderTime], readToday: Bool,
                     now: Date = .now, calendar: Calendar = .current) -> [PlannedReminder] {
        let slots = Array(
            Set(times.filter(\.isValid))
                .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
                .prefix(maxTimes)
        )
        guard !slots.isEmpty else { return [] }

        let today = calendar.startOfDay(for: now)
        var result: [PlannedReminder] = []

        for offset in 0..<horizonDays {
            if offset == 0 && readToday { continue }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let parts = calendar.dateComponents([.year, .month, .day], from: day)

            for (slotIndex, slot) in slots.enumerated() {
                guard let fire = calendar.date(bySettingHour: slot.hour, minute: slot.minute, second: 0, of: day),
                      fire > now else { continue }
                // Built from the requested day and slot (not the fire date) so
                // ids stay unique even if DST shifts a nonexistent local time.
                let id = String(format: "%@%04d-%02d-%02d-%02d%02d", idPrefix,
                                parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, slot.hour, slot.minute)
                result.append(PlannedReminder(id: id, fireDate: fire, messageIndex: (offset + slotIndex) % messageCount))
            }
        }
        return result
    }

    // MARK: - Persistence in @AppStorage (a JSON string)

    static func encode(_ times: [ReminderTime]) -> String {
        guard let data = try? JSONEncoder().encode(times) else { return "[]" }
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    static func decode(_ json: String) -> [ReminderTime] {
        guard let data = json.data(using: .utf8),
              let times = try? JSONDecoder().decode([ReminderTime].self, from: data) else { return [] }
        return times
    }
}
