//
//  AppSync.swift
//  ScripturePal
//
//  Everything that has to follow the user's reading data outside the app:
//  the widget snapshot and the reminder schedule. Called whenever the scene
//  phase changes, which is always before the user can look at the Home Screen
//  or let a reminder fire. That avoids hooking every place a read is logged
//  or deleted, and also covers Clear History, translation and theme changes.
//

import Foundation
import SwiftData
import WidgetKit

@MainActor
enum AppSync {

    /// Loaded once; only used to resolve Currently Reading book names.
    private static let bible = BibleManager()

    private static var isRunning = false
    private static var needsAnotherPass = false

    /// Runs one refresh at a time. Triggers overlap (scene phase changes,
    /// Settings edits, onboarding), and two interleaved runs could let an older
    /// one finish last and re-add today's reminder after the user had read.
    /// A call that arrives mid-run just asks for one more pass with fresh data.
    static func refresh(context: ModelContext) async {
        if isRunning { needsAnotherPass = true; return }
        isRunning = true
        repeat {
            needsAnotherPass = false
            await perform(context: context)
        } while needsAnotherPass
        isRunning = false
    }

    private static func perform(context: ModelContext) async {
        let defaults = UserDefaults.standard
        let records = (try? context.fetch(FetchDescriptor<ReadingRecord>())) ?? []
        let sessions = (try? context.fetch(FetchDescriptor<CurrentlyReading>())) ?? []

        let translation = defaults.string(forKey: "selectedTranslation") ?? BibleDefaults.translation()
        let theme = defaults.string(forKey: "selectedTheme") ?? "parchment"
        let readDates = records.map(\.date)

        let snapshot = WidgetSnapshot.make(
            readDates: readDates,
            books: books(sessions: sessions, records: records, translation: translation),
            theme: theme
        )
        SnapshotStore.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        // Reminders follow the same trigger so today's disappear once read.
        if defaults.bool(forKey: "remindersEnabled") {
            let times = ReminderPlanner.decode(defaults.string(forKey: "reminderTimes") ?? "[]")
            await ReminderManager.shared.rebuild(times: times, readToday: ReadingStats.readToday(readDates: readDates))
        } else {
            ReminderManager.shared.removeAll()
        }
    }

    /// Currently Reading sessions with progress, most recently read first.
    /// A session whose book isn't in the selected translation is skipped.
    private static func books(sessions: [CurrentlyReading], records: [ReadingRecord], translation: String) -> [WidgetSnapshot.Book] {
        let catalog = bible.books(for: translation)

        let rows: [(book: WidgetSnapshot.Book, recency: Date)] = sessions.compactMap { session in
            guard let info = catalog.first(where: { $0.canonicalKey == session.canonicalKey }) else { return nil }
            let inSession = records.filter { $0.canonicalKey == session.canonicalKey && $0.date >= session.addedAt }
            let read = Set(inSession.map(\.chapter)).filter { (1...max(info.chapters, 1)).contains($0) }.count
            let book = WidgetSnapshot.Book(
                canonicalKey: session.canonicalKey,
                name: info.name,
                chaptersRead: read,
                totalChapters: info.chapters,
                isFinished: session.completed || (info.chapters > 0 && read >= info.chapters)
            )
            return (book, inSession.map(\.date).max() ?? session.addedAt)
        }
        return rows.sorted { $0.recency > $1.recency }.map(\.book)
    }
}
