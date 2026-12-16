//
//  CurrentlyReadingWidget.swift
//  ScripturePalWidgets
//
//  Medium: progress through up to three books the user is reading. Tapping
//  opens the Library.
//

import SwiftUI
import WidgetKit

struct CurrentlyReadingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CurrentlyReadingWidget", provider: SnapshotProvider()) { entry in
            CurrentlyReadingWidgetView(entry: entry)
        }
        .configurationDisplayName(String(localized: "Currently reading"))
        .description(String(localized: "Progress through the books you're reading."))
        .supportedFamilies([.systemMedium])
    }
}

private struct CurrentlyReadingWidgetView: View {
    let entry: SnapshotEntry
    @Environment(\.colorScheme) private var scheme

    private let maxBooks = 3

    var body: some View {
        let theme = entry.state.palette(for: scheme)
        let books = Array(entry.state.books.prefix(maxBooks))

        Group {
            if books.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: "book.closed")
                        .font(.title2)
                        .foregroundColor(theme.textSecondary.opacity(0.7))
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Text("No books in progress")
                        .font(.system(.headline, design: .serif).weight(.bold))
                        .foregroundColor(theme.textPrimary)
                    Text("Pick one in the Library")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 10) {
                    ForEach(books) { book in
                        BookRow(book: book, theme: theme)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        // Widgets are a fixed size, so cap Dynamic Type at the largest standard size
        // instead of letting accessibility sizes truncate everything.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .containerBackground(for: .widget) { theme.background }
        .widgetURL(URL(string: "scripturepal://library"))
    }
}

private struct BookRow: View {
    let book: WidgetSnapshot.Book
    let theme: Theme

    private var fraction: Double {
        guard book.totalChapters > 0 else { return 0 }
        return book.isFinished ? 1 : min(Double(book.chaptersRead) / Double(book.totalChapters), 1)
    }

    private var progressText: String {
        book.isFinished ? String(localized: "Finished")
                        : String(localized: "\(book.chaptersRead) of \(book.totalChapters)")
    }

    private var spoken: String {
        book.isFinished
            ? String(localized: "\(book.name), finished")
            : String(localized: "\(book.name), \(book.chaptersRead) of \(book.totalChapters) chapters")
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(book.name)
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(progressText)
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(1)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.secondary.opacity(0.25))
                    Capsule().fill(theme.accent).frame(width: proxy.size.width * fraction)
                        .widgetAccentable()
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}
