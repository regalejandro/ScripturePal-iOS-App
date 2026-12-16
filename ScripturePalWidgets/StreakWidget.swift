//
//  StreakWidget.swift
//  ScripturePalWidgets
//
//  Small: the streak and whether today is done. Tapping opens Stats.
//

import SwiftUI
import WidgetKit

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StreakWidget", provider: SnapshotProvider()) { entry in
            StreakWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Streak"))
        .description(String(localized: "See your reading streak and whether today is done."))
        .supportedFamilies([.systemSmall])
    }
}

private struct StreakWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = entry.state.palette(for: scheme)
        StreakBlock(streak: entry.state.streak, theme: theme)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.state.streak.spokenSummary)
        // Widgets are a fixed size, so cap Dynamic Type at the largest standard
        // size instead of letting accessibility sizes truncate everything.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .containerBackground(for: .widget) { theme.background }
            .widgetURL(URL(string: "scripturepal://stats"))
    }
}
