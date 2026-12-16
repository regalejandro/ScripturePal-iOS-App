//
//  SnapshotProvider.swift
//  ScripturePalWidgets
//
//  One timeline provider for all three widgets. Entries are "now" and "the
//  next local midnight", so a streak flips from secured to at risk (or to
//  broken) on its own overnight, with no need to open the app.
//

import WidgetKit
import SwiftUI

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let state: WidgetState
}

struct SnapshotProvider: TimelineProvider {

    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, state: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(context.isPreview ? SnapshotEntry(date: .now, state: Self.sample) : entry(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let now = Date()
        let midnight = Calendar.current.nextDate(
            after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(3600 * 6)
        completion(Timeline(entries: [entry(at: now), entry(at: midnight)], policy: .after(midnight)))
    }

    /// Missing or unreadable snapshot → the empty state, never a crash.
    private func entry(at date: Date) -> SnapshotEntry {
        let snapshot = SnapshotStore.read() ?? .empty
        return SnapshotEntry(date: date, state: snapshot.state(now: date))
    }

    /// What the widget gallery shows.
    static let sample = WidgetState(
        streak: .secured(days: 12),
        grid: (0..<40).map { [0, 1, 2, 1, 0, 3, 1, 2][$0 % 8] },
        todayIndex: 39,
        books: [
            .init(canonicalKey: "john", name: "John", chaptersRead: 14, totalChapters: 21, isFinished: false),
            .init(canonicalKey: "psalms", name: "Psalms", chaptersRead: 62, totalChapters: 150, isFinished: false)
        ],
        theme: "parchment"
    )
}

extension WidgetState {
    /// The user's theme in the current light/dark appearance.
    func palette(for scheme: ColorScheme) -> Theme {
        let base = AppTheme(rawValue: theme) ?? .parchment
        return (scheme == .dark ? base.dark : base.light).theme
    }
}
