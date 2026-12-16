//
//  GroupManagerView.swift
//  ScripturePal
//
//  Manage categorization groups: view default groups (read-only) and create,
//  rename, fill, reorder, or delete custom user groups. Reachable from
//  BookDetailView, SettingsView, and GroupSelectionView.
//
//  Layout: this list → a group's page (its books, add/rename/delete) → a book.
//

import SwiftUI
import SwiftData

struct GroupManagerView: View {

    @AppStorage("selectedTranslation") var selectedTranslation = BibleDefaults.translation()
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var themeManager: ThemeManager
    @StateObject private var bible = BibleManager()

    @Query(sort: [SortDescriptor(\CustomGroup.sortOrder), SortDescriptor(\CustomGroup.createdAt)]) private var customGroups: [CustomGroup]

    /// When presented as a sheet, provides the top-right close action.
    var onClose: (() -> Void)?

    @State private var showingNewGroup = false
    /// Set by the name sheet, then opened once the sheet has finished dismissing.
    @State private var pendingOpen: CustomGroup?
    @State private var openedGroup: CustomGroup?
    @State private var isEditingGroups = false
    @State private var groupPendingDelete: CustomGroup?

    private var theme: Theme { themeManager.current }
    private var allBooks: [Book] { bible.books(for: selectedTranslation) }
    private var defaultGroups: [String] { bible.groups(for: selectedTranslation) }

    var body: some View {
        List {

            // MARK: Default groups
            Section {
                ForEach(defaultGroups, id: \.self) { group in
                    NavigationLink(value: DefaultGroupRef(name: group)) {
                        groupRow(name: DisplayName.group(group), count: bookCount(forDefault: group))
                    }
                }
            } header: {
                Text("Default Groups")
            } footer: {
                Text("Built-in groups come with each translation and can't be edited.")
            }
            .foregroundColor(theme.textPrimary)

            // MARK: Custom groups
            Section {
                if customGroups.isEmpty {
                    emptyCustomGroups
                } else {
                    ForEach(customGroups) { group in
                        if isEditingGroups {
                            // Plain row while editing: no link (so it isn't dimmed)
                            // and a grip showing it can be dragged.
                            groupRow(name: group.name, count: bookCount(for: group), showsGrip: true)
                        } else {
                            NavigationLink(value: group) {
                                groupRow(name: group.name, count: bookCount(for: group))
                            }
                        }
                    }
                    .onMove(perform: moveCustomGroups)
                    .onDelete { offsets in
                        groupPendingDelete = offsets.first.map { customGroups[$0] }
                    }
                }
            } header: {
                HStack {
                    Text("Custom Groups")
                    Spacer()
                    if !customGroups.isEmpty {
                        Button(isEditingGroups ? String(localized: "Done") : String(localized: "Edit")) {
                            withAnimation { isEditingGroups.toggle() }
                        }
                        .font(.subheadline.weight(.semibold))
                        .textCase(nil)
                        .foregroundColor(theme.primary)
                        .frame(minHeight: 44)
                    }
                }
            }
            .foregroundColor(theme.textPrimary)
            .environment(\.editMode, .constant(isEditingGroups ? .active : .inactive))
        }
        .navigationTitle("Manage Groups")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingNewGroup = true
                } label: {
                    Image(systemName: "plus")
                }
                .tint(theme.primary)
                .accessibilityLabel("New Group")
            }
            if let onClose {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundStyle(.primary)
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .navigationDestination(for: DefaultGroupRef.self) { ref in
            GroupBooksView(context: .defaultGroup(ref.name), allBooks: allBooks)
        }
        .navigationDestination(for: CustomGroup.self) { group in
            GroupBooksView(context: .custom(group), allBooks: allBooks)
        }
        .navigationDestination(item: $openedGroup) { group in
            GroupBooksView(context: .custom(group), allBooks: allBooks)
        }
        .sheet(isPresented: $showingNewGroup, onDismiss: {
            // Land on the new group so it can be filled right away.
            openedGroup = pendingOpen
            pendingOpen = nil
        }) {
            GroupNameSheet(
                title: String(localized: "New Group"),
                actionTitle: String(localized: "Create"),
                existingNames: customGroups.map(\.name)
            ) { name in
                pendingOpen = createGroup(named: name)
            }
        }
        .confirmationDialog(
            "Delete \(groupPendingDelete?.name ?? String(localized: "group"))?",
            isPresented: Binding(
                get: { groupPendingDelete != nil },
                set: { if !$0 { groupPendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: groupPendingDelete
        ) { group in
            Button("Delete Group", role: .destructive) {
                modelContext.delete(group)
                groupPendingDelete = nil
            }
            Button("Cancel", role: .cancel) { groupPendingDelete = nil }
        } message: { _ in
            Text("The books stay in your library. Only the group is removed.")
        }
    }

    // MARK: - Pieces

    private var emptyCustomGroups: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No custom groups yet")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.textPrimary)
            Text("Group books together, then choose from just those on the Select tab.")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
            Button {
                showingNewGroup = true
            } label: {
                Label("Create Group", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.primary)
            .padding(.top, 4)
        }
        .padding(.vertical, 4)
    }

    private func groupRow(name: String, count: Int, showsGrip: Bool = false) -> some View {
        HStack {
            Text(name)
                .foregroundColor(theme.textPrimary)
            Spacer()
            if showsGrip {
                Image(systemName: "line.3.horizontal")
                    .font(.body)
                    .foregroundColor(theme.textSecondary.opacity(0.8))
                    .accessibilityHidden(true)
            } else {
                Text("\(count) books")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
            }
        }
    }

    // MARK: - Helpers

    private func bookCount(forDefault group: String) -> Int {
        allBooks.filter { $0.groups.contains(group) }.count
    }

    /// Only books that exist in the current translation, so the count matches
    /// what the group's page lists (a group can hold books another canon has).
    private func bookCount(for group: CustomGroup) -> Int {
        let keys = Set(group.bookKeys)
        return allBooks.filter { keys.contains($0.canonicalKey) }.count
    }

    private func createGroup(named name: String) -> CustomGroup {
        let group = CustomGroup(name: name)
        group.sortOrder = (customGroups.map(\.sortOrder).max() ?? -1) + 1
        modelContext.insert(group)
        return group
    }

    /// Persists the new order by reassigning sequential sortOrder values.
    private func moveCustomGroups(from source: IndexSet, to destination: Int) {
        var reordered = customGroups
        reordered.move(fromOffsets: source, toOffset: destination)
        for (index, group) in reordered.enumerated() {
            group.sortOrder = index
        }
    }
}

// MARK: - Navigation values

/// Identifies a built-in group in the navigation stack.
private struct DefaultGroupRef: Hashable {
    let name: String
}

private enum GroupContext {
    case defaultGroup(String)
    case custom(CustomGroup)
}

// MARK: - GroupNameSheet

/// Small sheet for naming (or renaming) a group. The action stays disabled
/// until the name is non-empty and doesn't repeat another group's name.
struct GroupNameSheet: View {

    let title: String
    let actionTitle: String
    var message: String? = nil
    /// Names the new name must not match (case-insensitively).
    let existingNames: [String]
    let onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var themeManager: ThemeManager
    @State private var name: String
    @FocusState private var focused: Bool

    init(title: String,
         actionTitle: String,
         initialName: String = "",
         message: String? = nil,
         existingNames: [String],
         onSave: @escaping (String) -> Void) {
        self.title = title
        self.actionTitle = actionTitle
        self.message = message
        self.existingNames = existingNames
        self.onSave = onSave
        _name = State(initialValue: initialName)
    }

    private var theme: Theme { themeManager.current }
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDuplicate: Bool {
        existingNames.contains { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
    private var canSave: Bool { !trimmed.isEmpty && !isDuplicate }

    private func save() {
        guard canSave else { return }
        onSave(trimmed)
        dismiss()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Group name", text: $name)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(save)
                } footer: {
                    if isDuplicate {
                        Text("A group with this name already exists.")
                            .foregroundColor(theme.warning)
                    } else if let message {
                        Text(message)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(actionTitle, action: save)
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.height(260)])
        .onAppear { focused = true }
    }
}

// MARK: - GroupBooksView

/// One group's page: its books (tap to open one), and for custom groups the
/// actions to add books, rename, remove books, and delete the group.
private struct GroupBooksView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var themeManager: ThemeManager
    @Query private var allCustomGroups: [CustomGroup]

    let context: GroupContext
    let allBooks: [Book]

    @State private var showingAddBooks = false
    @State private var showingRename = false
    @State private var showingDeleteConfirmation = false

    private var theme: Theme { themeManager.current }

    private var customGroup: CustomGroup? {
        if case .custom(let group) = context { return group }
        return nil
    }

    private var title: String {
        switch context {
        case .defaultGroup(let name): return DisplayName.group(name)
        case .custom(let group):      return group.name
        }
    }

    /// The group's books that exist in the current translation, in canon order.
    private var books: [Book] {
        switch context {
        case .defaultGroup(let name):
            return allBooks.filter { $0.groups.contains(name) }
        case .custom(let group):
            let keys = Set(group.bookKeys)
            return allBooks.filter { keys.contains($0.canonicalKey) }
        }
    }

    /// Saved books that the current translation doesn't have.
    private var hiddenCount: Int {
        guard let group = customGroup else { return 0 }
        return max(0, group.bookKeys.count - books.count)
    }

    /// Footer explaining books that are saved but not in this translation.
    private var hiddenNote: String {
        let n = hiddenCount
        guard n > 0 else { return "" }
        return String(localized: "\(n) books in this group aren't in the current translation, so not shown.")
    }

    private var emptyMessage: String {
        customGroup != nil
            ? String(localized: "No books yet. Add some to choose from this group on the Select tab.")
            : String(localized: "No books in this group.")
    }

    @ViewBuilder
    private var addBooksSection: some View {
        if customGroup != nil {
            Section {
                Button {
                    showingAddBooks = true
                } label: {
                    Label("Add Books", systemImage: "plus.circle.fill")
                        .foregroundColor(theme.primary)
                }
            }
        }
    }

    @ViewBuilder
    private var booksList: some View {
        if books.isEmpty {
            Text(emptyMessage)
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
        } else if customGroup != nil {
            ForEach(books) { book in
                bookLink(book)
            }
            .onDelete(perform: removeBooks)
        } else {
            ForEach(books) { book in
                bookLink(book)
            }
        }
    }

    private func bookLink(_ book: Book) -> some View {
        NavigationLink {
            BookDetailView(book: book)
        } label: {
            bookRow(book)
        }
    }

    @ToolbarContentBuilder
    private var groupToolbar: some ToolbarContent {
        if customGroup != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingRename = true
                    } label: {
                        Label("Rename", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        showingDeleteConfirmation = true
                    } label: {
                        Label("Delete Group", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Group actions")
            }
            if !books.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
        }
    }

    var body: some View {
        List {
            addBooksSection

            Section {
                booksList
            } footer: {
                if hiddenCount > 0 {
                    Text(hiddenNote)
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { groupToolbar }
        .sheet(isPresented: $showingAddBooks) {
            if let group = customGroup {
                AddBooksSheet(group: group, allBooks: allBooks)
            }
        }
        .sheet(isPresented: $showingRename) {
            if let group = customGroup {
                GroupNameSheet(
                    title: String(localized: "Rename Group"),
                    actionTitle: String(localized: "Save"),
                    initialName: group.name,
                    existingNames: allCustomGroups.filter { $0 !== group }.map(\.name)
                ) { name in
                    group.name = name
                }
            }
        }
        .confirmationDialog(
            "Delete \(title)?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete Group", role: .destructive) { deleteGroup() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("The books stay in your library. Only the group is removed.")
        }
    }

    private func bookRow(_ book: Book) -> some View {
        HStack {
            Text(book.name)
                .foregroundColor(theme.textPrimary)
            Spacer()
            Text(book.testamentLabel)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
        }
    }

    private func removeBooks(at offsets: IndexSet) {
        guard let group = customGroup else { return }
        let toRemove = offsets.map { books[$0].canonicalKey }
        for key in toRemove {
            group.remove(key)
        }
    }

    /// Leaves the page first, then deletes, so this view isn't left reading a
    /// group that no longer exists.
    private func deleteGroup() {
        guard let group = customGroup else { return }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            modelContext.delete(group)
        }
    }
}

// MARK: - AddBooksSheet

/// A searchable checklist of every book, split by testament, for filling a
/// custom group in one go.
private struct AddBooksSheet: View {

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var themeManager: ThemeManager

    let group: CustomGroup
    let allBooks: [Book]

    @State private var searchText = ""

    private var theme: Theme { themeManager.current }

    private var matching: [Book] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return allBooks }
        return allBooks.filter { BookSearch.matches(query: query, name: $0.name) }
    }

    /// Testament labels in the order they first appear in the canon.
    private var sectionLabels: [String] {
        var seen = Set<String>()
        return allBooks.map(\.testamentLabel).filter { seen.insert($0).inserted }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(sectionLabels, id: \.self) { label in
                    let books = matching.filter { $0.testamentLabel == label }
                    if !books.isEmpty {
                        Section(label) {
                            ForEach(books) { book in
                                row(book)
                            }
                        }
                    }
                }
            }
            .overlay {
                if matching.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search books")
            .navigationTitle("Add Books")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func row(_ book: Book) -> some View {
        let isMember = group.contains(book.canonicalKey)
        return Button {
            if isMember {
                group.remove(book.canonicalKey)
            } else {
                group.add(book.canonicalKey)
            }
        } label: {
            HStack {
                Text(book.name)
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Image(systemName: isMember ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(isMember ? theme.primary : theme.textSecondary.opacity(0.6))
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isMember ? .isSelected : [])
    }
}
