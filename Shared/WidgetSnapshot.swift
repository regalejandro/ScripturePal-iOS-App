//
//  WidgetSnapshot.swift
//  ScripturePal
//
//  A tiny summary of the user's reading that the app writes into the App
//  Group container for the widgets to read. Widgets never open the SwiftData
//  store: moving that store into the group would risk existing users'
//  history, and reads only ever change inside the app, so a snapshot written
//  as the app goes inactive is never meaningfully stale.
//
//  The snapshot stores *facts* (the last streak day, daily counts as of a
//  day), and `state(now:)` derives what to show from the clock. That is what
//  lets a widget flip to "at risk" or "broken" at midnight without the app
//  running.
//

import Foundation

struct WidgetSnapshot: Codable, Equatable {

    /// One Currently Reading session, with its name already resolved in the
    /// user's translation and language (the widget never loads booknames.json).
    struct Book: Codable, Equatable, Identifiable {
        var canonicalKey: String
        var name: String
        var chaptersRead: Int
        var totalChapters: Int
        var isFinished: Bool
        var id: String { canonicalKey }
    }

    /// Length of the current run as of the last read.
    var streakLength: Int
    /// Start of the most recent read day in that run; nil when there is no streak.
    var streakEndDay: Date?
    /// Reads per day for the 40 days ending `generatedOn`, oldest first.
    var dayCounts: [Int]
    /// Start of the day this snapshot was written.
    var generatedOn: Date
    var books: [Book]
    /// Raw `AppTheme` name.
    var theme: String

    static let gridDays = 40

    static let empty = WidgetSnapshot(
        streakLength: 0,
        streakEndDay: nil,
        dayCounts: Array(repeating: 0, count: gridDays),
        generatedOn: Date(timeIntervalSince1970: 0),
        books: [],
        theme: "parchment"
    )
}

// MARK: - Streak state shown by widgets

enum StreakState: Equatable {
    /// Read today; the streak is safe.
    case secured(days: Int)
    /// Alive from yesterday but nothing read yet today.
    case atRisk(days: Int)
    case none
}

struct WidgetState: Equatable {
    var streak: StreakState
    /// Exactly `WidgetSnapshot.gridDays` counts, oldest first, ending today.
    var grid: [Int]
    var todayIndex: Int
    var books: [WidgetSnapshot.Book]
    var theme: String
}

extension WidgetSnapshot {

    /// Builds a snapshot from the app's data (pure, so it can be checked).
    static func make(readDates: [Date], books: [Book], theme: String,
                     now: Date = .now, calendar: Calendar = .current) -> WidgetSnapshot {
        let info = ReadingStats.streak(readDates: readDates, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)

        var endDay: Date?
        if info.current > 0 {
            endDay = ReadingStats.readToday(readDates: readDates, now: now, calendar: calendar)
                ? today
                : calendar.date(byAdding: .day, value: -1, to: today)
        }

        return WidgetSnapshot(
            streakLength: info.current,
            streakEndDay: endDay,
            dayCounts: ReadingStats.dayCounts(readDates: readDates, days: gridDays, now: now, calendar: calendar),
            generatedOn: today,
            books: books,
            theme: theme
        )
    }

    /// What to show at `now`, re-derived from the clock.
    func state(now: Date = .now, calendar: Calendar = .current) -> WidgetState {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!

        let streak: StreakState
        if streakLength > 0, let end = streakEndDay {
            if end >= today { streak = .secured(days: streakLength) }
            else if end == yesterday { streak = .atRisk(days: streakLength) }
            else { streak = .none }
        } else {
            streak = .none
        }

        // Slide the window forward: older days drop off, new days are unread.
        let shift = max(calendar.dateComponents([.day], from: generatedOn, to: today).day ?? 0, 0)
        var counts = dayCounts
        if counts.count != Self.gridDays {
            counts = Array(repeating: 0, count: Self.gridDays - min(counts.count, Self.gridDays))
                + counts.suffix(Self.gridDays)
        }
        let grid: [Int]
        if shift >= Self.gridDays {
            grid = Array(repeating: 0, count: Self.gridDays)
        } else {
            grid = Array(counts.dropFirst(shift)) + Array(repeating: 0, count: shift)
        }

        return WidgetState(streak: streak, grid: grid, todayIndex: Self.gridDays - 1, books: books, theme: theme)
    }
}

// MARK: - Storage

enum SnapshotStore {

    static let groupID = "group.AlejandroRegalado.ScripturePal"
    private static let fileName = "widget-snapshot.json"

    private static func fileURL(in directory: URL?) -> URL? {
        let base = directory ?? FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
        return base?.appendingPathComponent(fileName)
    }

    /// Writes atomically. Silently does nothing if the App Group isn't available.
    static func write(_ snapshot: WidgetSnapshot, to directory: URL? = nil) {
        guard let url = fileURL(in: directory) else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// nil when the file is missing or unreadable; callers fall back to `.empty`.
    static func read(from directory: URL? = nil) -> WidgetSnapshot? {
        guard let url = fileURL(in: directory), let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }
}
