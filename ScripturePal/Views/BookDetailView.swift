//
//  BookDetailView.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 11/18/25.
//

import SwiftUI
import SwiftData

struct BookDetailView: View {

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var themeManager: ThemeManager
    @EnvironmentObject var nextBookPrompt: NextBookPrompt
    @EnvironmentObject var confetti: ConfettiTrigger
    @AppStorage("selectedTranslation") private var selectedTranslation = BibleDefaults.translation()
    @AppStorage("suggestNextBook") private var suggestNextBook = true
    @StateObject private var bible = BibleManager()
    @Query(sort: [SortDescriptor(\CustomGroup.sortOrder), SortDescriptor(\CustomGroup.createdAt)]) private var customGroups: [CustomGroup]
    @Query private var currentlyReading: [CurrentlyReading]
    @Query private var completions: [BookCompletion]
    @Query private var records: [ReadingRecord]

    let book: Book

    // Logging flow state
    @State private var selectedChapter: Int?
    @State private var showingDatePicker = false
    @State private var pickedDate = Date()

    // Group management state
    @State private var showingNewGroup = false
    @State private var showingGroupManager = false

    // Reading session state
    /// The read that could start a session, while the inline "Start reading?"
    /// prompt is on screen.
    @State private var pendingAddToReadingRecord: ReadingRecord?
    /// Books whose "Start reading?" prompt the user turned down; never re-asked.
    @AppStorage("sessionPromptDismissedData") private var sessionPromptDismissedData: Data = Data("[]".utf8)
    /// The "Logged … · Undo" message, shown briefly after logging a chapter.
    @State private var toast: LogToast?

    /// Scales the heading and chapter squares with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 34
    /// True once the page's heading has scrolled out of view; the navigation
    /// bar then takes over showing the book's name.
    @State private var titleScrolledOff = false
    @ScaledMetric(relativeTo: .body) private var squareMinimum: CGFloat = 44
    @State private var showingStopReadingAlert = false

    /// A brief confirmation message, optionally with an Undo.
    private struct LogToast: Identifiable {
        let id = UUID()
        let message: String
        var undo: (() -> Void)? = nil
    }

    /// Reports where the page heading's bottom edge sits in the scroll view.
    private struct TitleBottomKey: PreferenceKey {
        static var defaultValue: CGFloat = .greatestFiniteMagnitude
        // Only the heading reports a real value; every other sibling reports the
        // huge default, so keep the smallest instead of letting the last one win.
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = min(value, nextValue()) }
    }

    init(book: Book) {
        self.book = book
        let key = book.canonicalKey
        _records = Query(filter: #Predicate<ReadingRecord> { $0.canonicalKey == key })
    }

    private var theme: Theme { themeManager.current }

    /// All groups this book belongs to: its built-in default groups plus any
    /// custom groups that currently contain it.
    private var membershipGroups: [String] {
        let custom = customGroups
            .filter { $0.contains(book.canonicalKey) }
            .map { $0.name }
        return book.groups.map(DisplayName.group) + custom
    }

    /// "Group" / "Groups" depending on how many groups the book belongs to.
    private var groupLabel: String {
        membershipGroups.count > 1 ? String(localized: "Groups") : String(localized: "Group")
    }

    /// Full testament name, expanded from the stored abbreviation (e.g. "OT").
    private var testamentName: String {
        switch book.section.trimmingCharacters(in: .whitespaces).uppercased() {
        case "OT", "OLD", "OLD TESTAMENT":
            return String(localized: "Old Testament")
        case "NT", "NEW", "NEW TESTAMENT":
            return String(localized: "New Testament")
        default:
            return book.section
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {

                header

                if showsSessionPrompt {
                    sessionPrompt
                        .transition(.opacity)
                }

                chaptersSection

                historySection

                readingLogSection
            }
            .id("pageTop")
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
            .animation(.easeInOut(duration: 0.25), value: showsSessionPrompt)
        }
        .coordinateSpace(name: "bookScroll")
        // Finishing the book here shows the finished card (Read Again / Done
        // Reading) in the header. Scroll all the way up: the card is always on
        // screen from the top, and sits more centrally there than if it were
        // pinned to the screen's top edge.
        .onChange(of: sessionCompleted) {
            if sessionCompleted {
                withAnimation { proxy.scrollTo("pageTop", anchor: .top) }
            }
        }
        }
        .onPreferenceChange(TitleBottomKey.self) { titleScrolledOff = $0 < 0 }
        .background(theme.background.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if let toast {
                // Same column as the page content (16pt padding inside a 640pt
                // cap), so on iPad the toast lines up with the cards above it
                // instead of spanning the whole screen.
                toastView(toast)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 12)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: toast?.id)
        // Dismisses the message on its own after a few seconds.
        .task(id: toast?.id) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { toast = nil }
        }
        // The heading in the page already shows the book's name, so the
        // navigation bar stays empty until the heading scrolls out of view.
        .navigationTitle(titleScrolledOff ? book.name : "")
        .navigationBarTitleDisplayMode(.inline)
        // Step 2 (optional): pick a custom date.
        .sheet(isPresented: $showingDatePicker) {
            datePickerSheet
        }
        // Confirm ending a session that already has logged progress.
        .alert("Stop reading \(book.name)?", isPresented: $showingStopReadingAlert) {
            Button("Stop Reading", role: .destructive) { removeFromCurrentlyReading() }
            Button("Keep Reading", role: .cancel) { }
        } message: {
            Text("All chapter checkmarks for this session will be removed. You won't be able to log a full reading of \(book.name) unless you read every chapter again.")
        }
        // New custom group (adds this book to it).
        .sheet(isPresented: $showingNewGroup) {
            GroupNameSheet(
                title: String(localized: "New Group"),
                actionTitle: String(localized: "Create"),
                message: String(localized: "\(book.name) will be added to the new group."),
                existingNames: customGroups.map(\.name)
            ) { name in
                createGroupAndAdd(named: name)
            }
        }
        .sheet(isPresented: $showingGroupManager) {
            NavigationStack {
                GroupManagerView(onClose: { showingGroupManager = false })
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {

            Text(book.name)
                .font(.system(size: titleSize, weight: .bold, design: .serif))
                .foregroundColor(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: TitleBottomKey.self,
                            value: geo.frame(in: .named("bookScroll")).maxY
                        )
                    }
                )

            // Subheading: which testament the book belongs to.
            Text(testamentName)
                .font(.title3.weight(.semibold))
                .foregroundColor(theme.primary)

            // Group membership (default + custom groups).
            Text("\(groupLabel): \(membershipGroups.joined(separator: ", "))")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)

            // Plain facts, not buttons: chapter count and lifetime reads.
            HStack(spacing: 6) {
                Image(systemName: "book.closed.fill")
                    .font(.caption)
                    .accessibilityHidden(true)
                Text("\(book.chapters) chapters")
                if timesRead > 0 {
                    Text("·")
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption)
                        .accessibilityHidden(true)
                    Text("Read \(timesRead) times")
                        .foregroundColor(theme.primary)
                }
            }
            .font(.subheadline.weight(.medium))
            .foregroundColor(theme.textSecondary)
            .padding(.top, 2)

            // Actions: group membership and the Currently Reading state.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    groupMenu
                    Spacer(minLength: 8)
                    readingToggle
                }
                VStack(alignment: .leading, spacing: 8) {
                    groupMenu
                    readingToggle
                }
            }
            .padding(.top, 4)

            // Finished the session: say so, with plainly labeled next steps.
            if isCurrentlyReading && sessionCompleted {
                finishedRow
                    .padding(.top, 4)

            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Custom group actions.
    private var groupMenu: some View {
        Menu {
            if !customGroups.isEmpty {
                Section("Add to Group") {
                    ForEach(customGroups) { group in
                        Button {
                            toggleMembership(group)
                        } label: {
                            if group.contains(book.canonicalKey) {
                                Label(group.name, systemImage: "checkmark")
                            } else {
                                Text(group.name)
                            }
                        }
                    }
                }
            }
            Button {
                showingNewGroup = true
            } label: {
                Label("New Group…", systemImage: "plus")
            }
            Button {
                showingGroupManager = true
            } label: {
                Label("Manage Groups", systemImage: "rectangle.3.group")
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "folder.badge.plus")
                Text("Add to Group")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(theme.primary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
    }

    /// Currently Reading toggle. Worded like the Library's menu so the same
    /// action has the same name everywhere.
    private var readingToggle: some View {
        Button {
            toggleCurrentlyReading()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isCurrentlyReading ? "checkmark.circle.fill" : "plus.circle")
                Text(isCurrentlyReading ? String(localized: "Currently Reading") : String(localized: "Add to Currently Reading"))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundColor(isCurrentlyReading ? theme.accent : theme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(
                Capsule()
                    .fill((isCurrentlyReading ? theme.accent : theme.secondary).opacity(0.12))
                    .padding(.vertical, 4)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: isCurrentlyReading)
        .accessibilityLabel(isCurrentlyReading ? String(localized: "Currently reading") : String(localized: "Add to Currently Reading"))
        .accessibilityHint(isCurrentlyReading ? String(localized: "Stops reading this book") : String(localized: "Starts a reading session"))
    }

    /// Shown after the last chapter of a session is logged and acknowledged.
    private var finishedRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("You've finished \(book.name)", systemImage: "checkmark.seal.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.textPrimary)

            HStack(spacing: 10) {
                Button {
                    startNewSession()
                } label: {
                    Text("Read Again")
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    finishReading()
                } label: {
                    Text("Done Reading")
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
            }
            .tint(theme.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .statsCardStyle(theme: theme)
    }

    // MARK: - Session prompt & toast

    private var dismissedPromptKeys: Set<String> {
        Set((try? JSONDecoder().decode([String].self, from: sessionPromptDismissedData)) ?? [])
    }

    private var showsSessionPrompt: Bool {
        pendingAddToReadingRecord != nil
        && !isCurrentlyReading
        && !dismissedPromptKeys.contains(book.canonicalKey)
    }

    /// Turning the prompt down hides it for this book for good; the Currently
    /// Reading button above is always there to start a session later.
    private func dismissSessionPrompt() {
        var keys = dismissedPromptKeys
        keys.insert(book.canonicalKey)
        sessionPromptDismissedData = (try? JSONEncoder().encode(keys.sorted())) ?? sessionPromptDismissedData
        pendingAddToReadingRecord = nil
    }

    /// Inline, non-blocking replacement for the old "Add to Currently Reading?" alert.
    private var sessionPrompt: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Start reading \(book.name)?")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.textPrimary)
            Text("A full reading only counts if you start a session. The chapter you just logged will be included.")
                .font(.caption)
                .foregroundColor(theme.textSecondary)
            HStack(spacing: 10) {
                Button {
                    confirmAddToReading()
                } label: {
                    Text("Start Reading")
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    dismissSessionPrompt()
                } label: {
                    Text("Not Now")
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.bordered)
            }
            .tint(theme.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .statsCardStyle(theme: theme)
    }

    private func toastView(_ toast: LogToast) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(theme.primary)
                .accessibilityHidden(true)
            Text(toast.message)
                .font(.subheadline.weight(.medium))
                .foregroundColor(theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let undo = toast.undo {
                Button("Undo") {
                    undo()
                    self.toast = nil
                }
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.primary)
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, toast.undo == nil ? 14 : 6)
        .padding(.vertical, toast.undo == nil ? 12 : 0)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .fill(theme.background)
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .stroke(theme.secondary.opacity(0.9), lineWidth: 1)
        )
    }

    private func showLogToast(for record: ReadingRecord, chapter: Int, date: Date) {
        let message = Calendar.current.isDateInToday(date)
            ? String(localized: "Logged \(book.name) \(chapter)")
            : String(localized: "Logged \(book.name) \(chapter) for \(date.formatted(date: .abbreviated, time: .shortened))")
        showToast(message) { undoLog(record) }
    }

    private func showToast(_ message: String, undo: (() -> Void)? = nil) {
        toast = LogToast(message: message, undo: undo)
        AccessibilityNotification.Announcement(message).post()
    }

    /// Takes back a just-logged read, including a completion it produced
    /// (same rule as deleting a read from the log).
    private func undoLog(_ record: ReadingRecord) {
        for completion in completions where completion.contributingRecordIDs.contains(record.id) {
            modelContext.delete(completion)
        }
        if pendingAddToReadingRecord?.id == record.id {
            pendingAddToReadingRecord = nil
        }
        modelContext.delete(record)
    }

    // MARK: - Chapters

    private var chaptersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Chapters")
                .font(.headline)
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(isCurrentlyReading
                 ? String(localized: "Tap a chapter to log a reading. Chapters read this session are marked.")
                 : String(localized: "Tap a chapter to log a reading."))
                .font(.caption)
                .foregroundColor(theme.textSecondary)

            // ~7 squares per row on an iPhone; more on larger screens.
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: squareMinimum), spacing: 8)],
                spacing: 8
            ) {
                ForEach(1...book.chapters, id: \.self) { chapter in
                    Button {
                        selectedChapter = chapter
                    } label: {
                        ChapterSquare(
                            number: chapter,
                            isSessionRead: isCurrentlyReading && sessionChapters.contains(chapter),
                            theme: theme
                        )
                    }
                    .buttonStyle(PressableSquareStyle())
                    .accessibilityHint("Opens logging options")
                    .popover(isPresented: optionsBinding(for: chapter)) {
                        logOptionsPopover(for: chapter)
                            .presentationCompactAdaptation(.popover)
                    }
                }
            }
        }
        .statsCardStyle(theme: theme)
    }

    // MARK: - History grid

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All-Time Reading")
                .font(.headline)
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            BookHistoryGrid(book: book, theme: theme)
        }
        .statsCardStyle(theme: theme)
    }

    // MARK: - Reading log

    private var readingLogSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reading Log")
                .font(.headline)
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            BookReadingLog(book: book, theme: theme)
        }
        .statsCardStyle(theme: theme)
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
            .navigationTitle(selectedChapter.map { "\(book.name) \($0)" } ?? String(localized: "Pick a Date and Time"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showingDatePicker = false
                        selectedChapter = nil
                    }
                    .tint(theme.warning)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        if let chapter = selectedChapter {
                            logReading(chapter: chapter, date: pickedDate)
                        }
                        showingDatePicker = false
                        selectedChapter = nil
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Log options popover

    /// The options popover for `chapter` is shown when it is the selected chapter
    /// and no date sheet is up. Anchors the popover to that specific square.
    private func optionsBinding(for chapter: Int) -> Binding<Bool> {
        Binding(
            get: { selectedChapter == chapter && !showingDatePicker },
            set: { isShown in
                if !isShown && selectedChapter == chapter {
                    selectedChapter = nil
                }
            }
        )
    }

    private func logOptionsPopover(for chapter: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Log \(book.name) \(chapter)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.textPrimary)

            // Today is what nearly everyone wants, so it's the prominent choice.
            Button {
                logReading(chapter: chapter, date: .now)
                selectedChapter = nil
            } label: {
                Label("Log for Today", systemImage: "checkmark.circle.fill")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)

            Button {
                pickedDate = Date()
                showingDatePicker = true
            } label: {
                Label("Log for a Specific Date", systemImage: "calendar")
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.bordered)
        }
        .tint(theme.primary)
        .padding(16)
        .frame(minWidth: 260)
        .background(theme.background)
    }

    // MARK: - Currently reading

    private var readingSession: CurrentlyReading? {
        currentlyReading.first { $0.canonicalKey == book.canonicalKey }
    }

    private var isCurrentlyReading: Bool {
        readingSession != nil
    }

    /// Chapters covered this session: any chapter with a logged read dated at
    /// or after the session started. Derived live from `records`, so editing
    /// or deleting a read automatically updates this (and the checkmarks).
    private var sessionChapters: Set<Int> {
        guard let session = readingSession else { return [] }
        return Set(records.filter { $0.date >= session.addedAt }.map { $0.chapter })
    }

    /// Whether the current session has been completed and acknowledged.
    private var sessionCompleted: Bool {
        readingSession?.completed ?? false
    }

    /// How many times this book has been read cover-to-cover.
    private var timesRead: Int {
        completions.filter { $0.canonicalKey == book.canonicalKey }.count
    }

    private func toggleCurrentlyReading() {
        if let existing = readingSession {
            // If the session already has logged progress, confirm before
            // discarding it — the checkmarks disappear and a cover-to-cover
            // read won't be possible until every chapter is read again.
            if !sessionChapters.isEmpty {
                showingStopReadingAlert = true
            } else {
                modelContext.delete(existing)
            }
        } else {
            modelContext.insert(CurrentlyReading(canonicalKey: book.canonicalKey))
            pendingAddToReadingRecord = nil
            Haptics.addedToCurrentlyReading()
        }
    }

    // MARK: - Next book

    /// The book after this one in the current translation's canonical order.
    ///
    /// Deliberately does not wrap: finishing the canon's last book (Revelation
    /// in most translations) returns nil, so the user is congratulated and left
    /// alone rather than pointed back at Genesis. Also nil if the book isn't in
    /// the current translation at all.
    private var nextBook: Book? {
        let books = bible.books(for: selectedTranslation)
        guard let index = books.firstIndex(where: { $0.canonicalKey == book.canonicalKey }),
              books.indices.contains(index + 1)
        else { return nil }
        return books[index + 1]
    }

    /// Offers the next book after "Done Reading" — unless the suggestion is
    /// switched off in Settings, there is no next book, or it's already in
    /// Currently Reading. Not used by "Read Again".
    private func offerNextBook() {
        guard suggestNextBook,
              let next = nextBook,
              !currentlyReading.contains(where: { $0.canonicalKey == next.canonicalKey })
        else { return }
        nextBookPrompt.offer(next, after: book.name)
    }

    /// Begin a fresh session for an already-current book (Read Again). Resets
    /// the session start so earlier reads no longer count toward it.
    private func startNewSession() {
        guard let session = readingSession else { return }
        session.addedAt = .now
        session.completed = false
    }

    /// "Done Reading" on the finished card: ends the session, offers the next
    /// book, and leaves the page. The prompt lives at the root, so it outlives
    /// this view and lands on whatever screen pushed it.
    private func finishReading() {
        removeFromCurrentlyReading()
        offerNextBook()
        dismiss()
    }

    private func removeFromCurrentlyReading() {
        if let session = readingSession {
            modelContext.delete(session)
        }
    }

    /// Starts a session for a book that wasn't being read, anchored to the
    /// chapter that was just logged so that read counts toward it. Only
    /// offered for multi-chapter books, so a single chapter can never
    /// complete the book on its own.
    private func confirmAddToReading() {
        guard let record = pendingAddToReadingRecord else { return }
        let session = CurrentlyReading(canonicalKey: book.canonicalKey)
        session.addedAt = record.date
        modelContext.insert(session)
        pendingAddToReadingRecord = nil
        Haptics.addedToCurrentlyReading()
    }

    /// True once every chapter 1...book.chapters has a record dated at/after
    /// `session.addedAt`, treating `justLogged` as already present even
    /// though the @Query feeding `records` may not have caught up to it yet.
    private func sessionCoversAllChapters(session: CurrentlyReading, includingJustLogged justLogged: ReadingRecord) -> Bool {
        var chapters = Set(records.filter { $0.date >= session.addedAt }.map { $0.chapter })
        chapters.insert(justLogged.chapter)
        return chapters.isSuperset(of: 1...book.chapters)
    }

    /// For each chapter 1...book.chapters, the id of the earliest record (at
    /// or after the session start) that satisfied it — the reads this
    /// completion depends on. If any of them is later deleted, the
    /// completion they produced should be revoked.
    private func contributingRecordIDs(session: CurrentlyReading, justLogged: ReadingRecord) -> [UUID] {
        var earliestByChapter: [Int: ReadingRecord] = [:]
        for record in records + [justLogged] where record.date >= session.addedAt {
            if let existing = earliestByChapter[record.chapter] {
                if record.date < existing.date { earliestByChapter[record.chapter] = record }
            } else {
                earliestByChapter[record.chapter] = record
            }
        }
        return (1...book.chapters).compactMap { earliestByChapter[$0]?.id }
    }

    /// Records a chapter read this session. Returns true if this read just
    /// completed the book cover-to-cover (so the caller can show the
    /// completion prompt instead of the normal confirmation).
    @discardableResult
    private func recordSessionRead(_ record: ReadingRecord) -> Bool {
        guard let session = readingSession, !session.completed else { return false }
        guard sessionCoversAllChapters(session: session, includingJustLogged: record) else { return false }

        session.completed = true
        let ids = contributingRecordIDs(session: session, justLogged: record)
        modelContext.insert(BookCompletion(canonicalKey: book.canonicalKey, contributingRecordIDs: ids))
        return true
    }

    // MARK: - Custom groups

    /// Adds or removes this book, and says which happened (with Undo).
    private func toggleMembership(_ group: CustomGroup) {
        let wasMember = group.contains(book.canonicalKey)
        flipMembership(group)
        showToast(wasMember ? String(localized: "Removed from \(group.name)") : String(localized: "Added to \(group.name)")) {
            flipMembership(group)
        }
    }

    private func flipMembership(_ group: CustomGroup) {
        if group.contains(book.canonicalKey) {
            group.remove(book.canonicalKey)
        } else {
            group.add(book.canonicalKey)
        }
    }

    private func createGroupAndAdd(named name: String) {
        let group = CustomGroup(name: name, bookKeys: [book.canonicalKey])
        // Goes last, like groups made in Manage Groups.
        group.sortOrder = (customGroups.map(\.sortOrder).max() ?? -1) + 1
        modelContext.insert(group)
        showToast(String(localized: "Created \(name) with \(book.name)")) {
            modelContext.delete(group)
        }
    }

    // MARK: - Logging

    /// Success haptic plus confetti for finishing a book.
    private func celebrateCompletion() {
        Haptics.bookCompleted()
        confetti.fire()
    }

    private func logReading(chapter: Int, date: Date) {
        let record = ReadingRecord(canonicalKey: book.canonicalKey, chapter: chapter, date: date)
        modelContext.insert(record)

        if isCurrentlyReading {
            // Track session progress. If this read finished the book, celebrate
            // instead of the usual toast; the finished card takes it from there.
            if recordSessionRead(record) {
                celebrateCompletion()
                return
            }
            Haptics.chapterLogged()
        } else if book.chapters == 1 {
            // A single-chapter book is finished outright by this one read, so
            // there's no session to start — just record the completion. No
            // confetti: celebrations are for planned completions (a session),
            // and this reader may simply have happened to read it.
            modelContext.insert(BookCompletion(canonicalKey: book.canonicalKey, contributingRecordIDs: [record.id]))
            Haptics.chapterLogged()
        } else {
            // Not currently reading a multi-chapter book: offer (inline) to
            // start a session so future reads count toward it.
            pendingAddToReadingRecord = record
            Haptics.chapterLogged()
        }

        showLogToast(for: record, chapter: chapter, date: date)
    }
}

// MARK: - ChapterSquare

private struct ChapterSquare: View {
    let number: Int
    var isSessionRead: Bool = false
    let theme: Theme

    @ScaledMetric(relativeTo: .body) private var numberSize: CGFloat = 16
    @ScaledMetric(relativeTo: .caption) private var badgeSize: CGFloat = 12

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(isSessionRead ? theme.primary.opacity(0.22) : theme.secondary.opacity(0.18))
            .aspectRatio(1, contentMode: .fit)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isSessionRead ? theme.primary : theme.secondary.opacity(0.9),
                            lineWidth: isSessionRead ? 1.5 : 1)
            )
            .overlay(
                Text("\(number)")
                    .font(.system(size: numberSize, weight: .semibold, design: .rounded))
                    .foregroundColor(isSessionRead ? theme.primary : theme.textPrimary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(2)
            )
            // Session-read check badge in the corner.
            .overlay(alignment: .topTrailing) {
                if isSessionRead {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: badgeSize))
                        .foregroundStyle(theme.primary)
                        .background(Circle().fill(theme.background))
                        .padding(2)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: isSessionRead)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Chapter \(number)")
            .accessibilityValue(isSessionRead ? String(localized: "Read this session") : "")
    }
}

// MARK: - PressableSquareStyle

/// Subtle press feedback so the chapter squares read as tappable.
private struct PressableSquareStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressableSquare(configuration: configuration)
    }
}

/// Separate view so it can read Reduce Motion; with it on, a press only dims.
private struct PressableSquare: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.9 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - BookHistoryGrid

/// All-time heatmap for a single book, reusing the StatsView grid style.
/// Isolated so its @Query reacts live to new readings for this book.
private struct BookHistoryGrid: View {

    let book: Book
    let theme: Theme

    @Query private var records: [ReadingRecord]

    private let squareSize: CGFloat = 12
    private let gap: CGFloat = 3

    init(book: Book, theme: Theme) {
        self.book = book
        self.theme = theme
        let key = book.canonicalKey
        _records = Query(filter: #Predicate<ReadingRecord> { $0.canonicalKey == key })
    }

    private var chapterCounts: [Int: Int] {
        var counts: [Int: Int] = [:]
        for record in records {
            counts[record.chapter, default: 0] += 1
        }
        return counts
    }

    private var chaptersRead: Int {
        chapterCounts.filter { $0.value > 0 && $0.key <= book.chapters }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("One square per chapter. Darker squares have been read more times.")
                .font(.caption)
                .foregroundColor(theme.textSecondary)

            // Adaptive grid reflows to the available width automatically, so it
            // can't get stuck at a stale (landscape) width on rotation.
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: squareSize, maximum: squareSize), spacing: gap)],
                alignment: .leading,
                spacing: gap
            ) {
                ForEach(1...max(1, book.chapters), id: \.self) { chapter in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Heat.color(level: chapterCounts[chapter] ?? 0, theme: theme))
                        .frame(width: squareSize, height: squareSize)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)

            HeatLegend(theme: theme)
        }
        // One spoken summary instead of one silent square per chapter.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Times each chapter has been read")
        .accessibilityValue("\(chaptersRead) of \(book.chapters) chapters read at least once, \(records.count) reads in total")
    }
}

// MARK: - BookReadingLog

/// The shared reading log scoped to a single book. Isolated so its @Query
/// reacts live to readings logged, edited, or deleted for this book.
private struct BookReadingLog: View {

    let book: Book
    let theme: Theme

    @Query private var records: [ReadingRecord]
    @Query private var completions: [BookCompletion]

    init(book: Book, theme: Theme) {
        self.book = book
        self.theme = theme
        let key = book.canonicalKey
        _records = Query(filter: #Predicate<ReadingRecord> { $0.canonicalKey == key })
        _completions = Query(filter: #Predicate<BookCompletion> { $0.canonicalKey == key })
    }

    var body: some View {
        ReadingLogView(
            records: records,
            completions: completions,
            bookName: { _ in book.name },
            theme: theme,
            showsBookName: false,
            emptyMessage: String(localized: "No chapters logged yet. Tap a chapter above to log one.")
        )
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        BookDetailView(book: Book(id: 1, name: "Genesis", chapters: 50, groups: ["Pentateuch"], section: "Old Testament", canonicalKey: "genesis"))
            .environmentObject(ThemeManager())
            .environmentObject(NextBookPrompt())
            .environmentObject(ConfettiTrigger())
    }
}
