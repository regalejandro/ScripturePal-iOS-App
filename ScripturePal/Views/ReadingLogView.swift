//
//  ReadingLogView.swift
//  ScripturePal
//
//  A reusable, date-grouped log of logged readings with edit/delete support.
//  Shared by HistoricalStatsView (all books) and BookDetailView (one book).
//

import SwiftUI
import SwiftData

/// One entry in the log: either a single chapter read, or a cover-to-cover
/// book completion (shown with a different symbol).
private enum LogEntry: Identifiable {
    case chapter(ReadingRecord)
    case completion(BookCompletion)

    var id: PersistentIdentifier {
        switch self {
        case .chapter(let record): return record.persistentModelID
        case .completion(let event): return event.persistentModelID
        }
    }

    var date: Date {
        switch self {
        case .chapter(let record): return record.date
        case .completion(let event): return event.completedAt
        }
    }
}

struct ReadingLogView: View {

    /// The chapter reads to display. The caller decides the scope (all books, one book…).
    let records: [ReadingRecord]
    /// The book completions to display alongside the chapter reads.
    var completions: [BookCompletion] = []
    /// Resolves a canonicalKey to its display book name.
    let bookName: (String) -> String
    let theme: Theme
    /// Number of most-recent logged dates shown before "Show All".
    var defaultDayCount: Int = 7
    /// False when the log is already scoped to one book, where repeating the
    /// book's name on every row would only add noise.
    var showsBookName: Bool = true
    /// Shown when there's nothing logged at all.
    var emptyMessage: String = String(localized: "No reads logged yet.")
    /// Adds a "filter by book" menu (for the all-books log).
    var allowsBookFilter: Bool = false
    /// When set, tapping a row opens that book.
    var bookFor: ((String) -> Book?)? = nil

    @State private var showAll = false
    /// canonicalKey of the book the log is narrowed to, if any.
    @State private var filterKey: String?

    // MARK: Filtered data

    private var visibleRecords: [ReadingRecord] {
        guard let filterKey else { return records }
        return records.filter { $0.canonicalKey == filterKey }
    }

    private var visibleCompletions: [BookCompletion] {
        guard let filterKey else { return completions }
        return completions.filter { $0.canonicalKey == filterKey }
    }

    /// Books that appear in the log, by display name, for the filter menu.
    private var filterableKeys: [String] {
        Set(records.map(\.canonicalKey)).union(completions.map(\.canonicalKey))
            .sorted { bookName($0) < bookName($1) }
    }

    /// Logged entries grouped by calendar day, newest day first and newest
    /// entry first within each day.
    private var entriesByDay: [(day: Date, entries: [LogEntry])] {
        let cal = Calendar.current
        let entries: [LogEntry] = visibleRecords.map(LogEntry.chapter) + visibleCompletions.map(LogEntry.completion)
        let groups = Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
        return groups
            .map { (day: $0.key, entries: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }

    private var earliestDate: Date? {
        visibleRecords.map(\.date).min()
    }

    private func dayTitle(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return String(localized: "Today") }
        if cal.isDateInYesterday(day) { return String(localized: "Yesterday") }
        return day.formatted(date: .long, time: .omitted)
    }

    // MARK: Header (total, and the optional book filter)

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(visibleRecords.count) reads logged")
                    .font(.title3.weight(.bold))
                    .foregroundColor(theme.textPrimary)
                if let earliest = earliestDate {
                    Text("Since \(earliest.formatted(date: .long, time: .omitted))")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }
            }

            Spacer(minLength: 0)

            if allowsBookFilter && filterableKeys.count > 1 {
                Menu {
                    Picker("Book", selection: $filterKey) {
                        Text("All Books").tag(String?.none)
                        ForEach(filterableKeys, id: \.self) { key in
                            Text(bookName(key)).tag(String?.some(key))
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: filterKey == nil
                              ? "line.3.horizontal.decrease.circle"
                              : "line.3.horizontal.decrease.circle.fill")
                        Text(filterKey.map(bookName) ?? String(localized: "All Books"))
                            .lineLimit(1)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.primary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Filter by book")
                .accessibilityValue(filterKey.map(bookName) ?? String(localized: "All Books"))
            }
        }
    }

    /// Opens a book from a row, when the caller supplied a way to find it.
    private func book(for key: String) -> Book? { bookFor?(key) }

    var body: some View {
        if records.isEmpty && completions.isEmpty {
            Text(emptyMessage)
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        } else {
            let allDays = entriesByDay
            let visibleDays = showAll ? allDays : Array(allDays.prefix(defaultDayCount))

            // Lazy, so a long history doesn't build every card up front.
            LazyVStack(alignment: .leading, spacing: 16) {

                header

                ForEach(visibleDays, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(dayTitle(group.day))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(theme.textSecondary)
                            .accessibilityAddTraits(.isHeader)

                        ForEach(group.entries) { entry in
                            switch entry {
                            case .chapter(let record):
                                LoggedReadCard(
                                    record: record,
                                    bookName: bookName(record.canonicalKey),
                                    theme: theme,
                                    showsBookName: showsBookName,
                                    book: book(for: record.canonicalKey)
                                )
                            case .completion(let event):
                                LoggedCompletionCard(
                                    completion: event,
                                    bookName: bookName(event.canonicalKey),
                                    theme: theme,
                                    showsBookName: showsBookName,
                                    book: book(for: event.canonicalKey)
                                )
                            }
                        }
                    }
                }

                // Show All / Show Less toggle (only when beyond the default count).
                if allDays.count > defaultDayCount {
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showAll.toggle()
                        }
                    } label: {
                        Text(showAll ? String(localized: "Show Less") : String(localized: "Show all \(allDays.count) days"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(theme.primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
            }
        }
    }
}

// MARK: - Row pieces shared by both card types

/// The row's "more" button. A standard ellipsis (not a pencil) because the
/// menu holds destructive actions too, and a full 44pt target.
private struct RowMenuLabel: View {
    let theme: Theme

    var body: some View {
        Image(systemName: "ellipsis.circle")
            .font(.title3)
            .foregroundColor(theme.primary)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
    }
}

/// Wraps a row's leading content in a link to its book when there is one.
private struct RowLeading<Content: View>: View {
    let book: Book?
    let theme: Theme
    @ViewBuilder let content: Content

    var body: some View {
        if let book {
            NavigationLink {
                BookDetailView(book: book)
            } label: {
                HStack(spacing: 8) {
                    content
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(theme.textSecondary.opacity(0.7))
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - LoggedReadCard

struct LoggedReadCard: View {

    @Environment(\.modelContext) private var modelContext
    @Query private var completions: [BookCompletion]
    @Query private var sessions: [CurrentlyReading]

    let record: ReadingRecord
    let bookName: String
    let theme: Theme
    /// False in a single book's log, where the chapter alone is the title.
    var showsBookName: Bool = true
    /// The book to open when the row is tapped, if any.
    var book: Book? = nil

    @State private var showingDatePicker = false
    @State private var pickedDate = Date()
    @State private var showingDeleteConfirmation = false

    private var title: String {
        showsBookName ? "\(bookName) \(record.chapter)" : String(localized: "Chapter \(record.chapter)")
    }

    /// Whether deleting this read would also take back a finished book.
    private var revokesCompletion: Bool {
        completions.contains { $0.contributingRecordIDs.contains(record.id) }
    }

    var body: some View {
        HStack(spacing: 0) {
            RowLeading(book: book, theme: theme) {
                HStack(spacing: 12) {
                    Image(systemName: "book.closed.fill")
                        .font(.subheadline)
                        .foregroundColor(theme.primary)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(theme.textPrimary)
                        Text(record.date.formatted(date: .omitted, time: .shortened))
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            // Edit / delete menu.
            Menu {
                Button {
                    pickedDate = record.date
                    showingDatePicker = true
                } label: {
                    Label("Edit Date and Time", systemImage: "calendar")
                }

                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                RowMenuLabel(theme: theme)
            }
            .accessibilityLabel("Actions for \(bookName) chapter \(record.chapter)")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .fill(theme.secondary.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .stroke(theme.secondary.opacity(0.9), lineWidth: 1)
        )
        .sheet(isPresented: $showingDatePicker) {
            datePickerSheet
        }
        .confirmationDialog(
            "Delete \(bookName) \(record.chapter)?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteRecord() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(revokesCompletion
                 ? String(localized: "This read counts toward finishing \(bookName). Deleting it also removes that completion.")
                 : String(localized: "This removes the read from your log."))
        }
    }

    /// Deleting a logged read also revokes any book completion that depended
    /// on it — a "times read" can only stand if every chapter that earned it
    /// is still logged. If the revoked completion belongs to the book's
    /// active session, that session is no longer actually complete, so its
    /// "completed" flag (which gates the Read Again / Remove buttons and the
    /// one-time alert) is cleared too.
    private func deleteRecord() {
        for event in completions where event.contributingRecordIDs.contains(record.id) {
            modelContext.delete(event)
            if let session = sessions.first(where: { $0.canonicalKey == event.canonicalKey }) {
                session.completed = false
            }
        }
        modelContext.delete(record)
    }

    // MARK: - Date picker sheet

    private var datePickerSheet: some View {
        NavigationStack {
            // Scrolls, since the date-and-time picker is taller than a half sheet.
            ScrollView {
                DatePicker(
                    "Reading Date and Time",
                    selection: $pickedDate,
                    in: ...Date(),
                    displayedComponents: [.date, .hourAndMinute]
                )
                .datePickerStyle(.graphical)
                .tint(theme.primary)
                .padding()
            }
            .background(theme.background.ignoresSafeArea())
            .navigationTitle("\(bookName) \(record.chapter)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingDatePicker = false }
                        .tint(theme.warning)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        record.date = pickedDate
                        showingDatePicker = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - LoggedCompletionCard

/// A cover-to-cover book completion in the reading log, shown with a
/// different symbol than individual chapter reads.
struct LoggedCompletionCard: View {

    @Environment(\.modelContext) private var modelContext
    @Query private var sessions: [CurrentlyReading]

    let completion: BookCompletion
    let bookName: String
    let theme: Theme
    var showsBookName: Bool = true
    var book: Book? = nil

    @State private var showingDeleteConfirmation = false

    private var title: String {
        showsBookName ? String(localized: "Finished \(bookName)") : String(localized: "Finished reading")
    }

    var body: some View {
        HStack(spacing: 0) {
            RowLeading(book: book, theme: theme) {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.subheadline)
                        .foregroundColor(theme.primary)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(theme.textPrimary)
                        Text(completion.completedAt.formatted(date: .omitted, time: .shortened))
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }

            Menu {
                Button(role: .destructive) {
                    showingDeleteConfirmation = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } label: {
                RowMenuLabel(theme: theme)
            }
            .accessibilityLabel("Actions for finishing \(bookName)")
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .fill(theme.primary.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .stroke(theme.primary.opacity(0.5), lineWidth: 1)
        )
        .confirmationDialog(
            "Remove this completion?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { deleteCompletion() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("\(bookName) will no longer count as read cover to cover. The chapters you logged stay in your log.")
        }
    }

    /// Revoking a completion directly means the active session (if this is
    /// it) is no longer actually complete, so its "completed" flag is
    /// cleared too — otherwise the Read Again / Remove buttons would stay
    /// stuck on and the session could never finish again.
    private func deleteCompletion() {
        if let session = sessions.first(where: { $0.canonicalKey == completion.canonicalKey }) {
            session.completed = false
        }
        modelContext.delete(completion)
    }
}
