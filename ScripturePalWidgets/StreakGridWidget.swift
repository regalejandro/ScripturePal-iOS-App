//
//  StreakGridWidget.swift
//  ScripturePalWidgets
//
//  Medium: the streak beside the last 40 days of reading. Tapping opens Stats.
//

import SwiftUI
import WidgetKit

struct StreakGridWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StreakGridWidget", provider: SnapshotProvider()) { entry in
            StreakGridWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Streak and 40 days"))
        .description(String(localized: "Your streak with the last 40 days of reading."))
        .supportedFamilies([.systemMedium])
    }
}

private struct StreakGridWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.colorScheme) private var scheme

    private let columns = 8

    /// Same bucketing as the app's 40-day grid: relative to the busiest day.
    private func level(_ count: Int, max maxCount: Int) -> Int {
        guard count > 0, maxCount > 0 else { return 0 }
        return Swift.max(1, Int((5 * Double(count) / Double(maxCount)).rounded(.up)))
    }

    private var summary: String {
        let active = entry.state.grid.filter { $0 > 0 }.count
        return entry.state.streak.spokenSummary + ". " + String(localized: "Read on \(active) of the last 40 days")
    }

    var body: some View {
        let theme = entry.state.palette(for: scheme)
        let grid = entry.state.grid
        let maxCount = grid.max() ?? 0

        HStack(spacing: 16) {
            StreakBlock(streak: entry.state.streak, theme: theme)
                .frame(maxWidth: 120)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: columns), spacing: 3) {
                ForEach(grid.indices, id: \.self) { i in
                    let isUnreadToday = i == entry.state.todayIndex && grid[i] == 0
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Heat.color(level: level(grid[i], max: maxCount), theme: theme))
                        .aspectRatio(1, contentMode: .fit)
                        // The "do it now" cue: today's square is outlined while unread.
                        .overlay {
                            if isUnreadToday {
                                RoundedRectangle(cornerRadius: 3).strokeBorder(theme.accent, lineWidth: 1.5)
                            }
                        }
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
        // Widgets are a fixed size, so cap Dynamic Type at the largest standard size
        // instead of letting accessibility sizes truncate everything.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .containerBackground(for: .widget) { theme.background }
        .widgetURL(URL(string: "scripturepal://stats"))
    }
}
