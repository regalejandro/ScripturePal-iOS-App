//
//  ReadingStats.swift
//  ScripturePal
//
//  Streak and per-day read counts, computed from nothing but read dates.
//  Lives here (Foundation only) instead of inside StatsView so the Stats
//  screen, the widget snapshot and the standalone logic check all share one
//  implementation, which means a widget can never show a streak the app
//  wouldn't.
//

import Foundation

/// Streak length plus the dates that bound it.
struct StreakInfo: Equatable {
    var current: Int = 0
    var currentStart: Date?
    var best: Int = 0
    var bestStart: Date?
    var bestEnd: Date?
}

enum ReadingStats {

    /// Current and best streak for the given read dates.
    ///
    /// The current streak counts from today if today has reads, otherwise from
    /// yesterday: it's still alive until a full day passes with no reads.
    static func streak(readDates: [Date], now: Date = .now, calendar cal: Calendar = .current) -> StreakInfo {
        let days = Set(readDates.map { cal.startOfDay(for: $0) }).sorted()
        guard !days.isEmpty else { return StreakInfo() }
        let daySet = Set(days)

        var info = StreakInfo()

        // ── Current streak ──────────────────────────────────────────────────
        let today = cal.startOfDay(for: now)
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let startDay = daySet.contains(today) ? today
                     : (daySet.contains(yesterday) ? yesterday : nil)

        if let startDay {
            var checkDay = startDay
            while daySet.contains(checkDay) {
                info.current += 1
                info.currentStart = checkDay
                checkDay = cal.date(byAdding: .day, value: -1, to: checkDay)!
            }
        }

        // ── Best streak (with its date range) ───────────────────────────────
        var best = 1, run = 1
        var runStart = days[0]
        info.bestStart = days[0]
        info.bestEnd = days[0]
        for i in 1..<days.count {
            let gap = cal.dateComponents([.day], from: days[i - 1], to: days[i]).day ?? 0
            if gap == 1 {
                run += 1
            } else {
                run = 1
                runStart = days[i]
            }
            if run > best {
                best = run
                info.bestStart = runStart
                info.bestEnd = days[i]
            }
        }
        info.best = best

        return info
    }

    /// Reads per day for the last `days` days, oldest first; the last element
    /// is today.
    static func dayCounts(readDates: [Date], days: Int, now: Date = .now, calendar cal: Calendar = .current) -> [Int] {
        let today = cal.startOfDay(for: now)
        var dayCount: [Date: Int] = [:]
        for date in readDates {
            dayCount[cal.startOfDay(for: date), default: 0] += 1
        }
        return (0..<days).reversed().map { offset in
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            return dayCount[day] ?? 0
        }
    }

    /// True once any chapter has been logged today.
    static func readToday(readDates: [Date], now: Date = .now, calendar cal: Calendar = .current) -> Bool {
        readDates.contains { cal.isDate($0, inSameDayAs: now) }
    }
}
