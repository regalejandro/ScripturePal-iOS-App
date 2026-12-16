//
//  GroupSelectionView.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 12/1/25.
//

import SwiftUI
import SwiftData

struct GroupSelectionView: View {
    @Binding var selectedGroups: [String]
    @Binding var groupMode: String  // "all" or "custom"

    @Binding var selectedGroupsBackup: [String]
    /// Selected custom groups, stored by CustomGroup.uuid.uuidString.
    @Binding var selectedCustomGroups: [String]
    /// Whether books on the Currently Reading list are included in the selection.
    @Binding var includeCurrentlyReading: Bool

    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\CustomGroup.sortOrder), SortDescriptor(\CustomGroup.createdAt)]) private var customGroups: [CustomGroup]
    @Query private var currentlyReading: [CurrentlyReading]

    let allGroups: [String]
    /// Every book in the current translation, for the per-group counts.
    let books: [Book]

    private var theme: Theme { themeManager.current }

    /// Switching to "All Books" remembers the custom picks so switching back
    /// restores them.
    private var modeBinding: Binding<String> {
        Binding(
            get: { groupMode },
            set: { newMode in
                guard newMode != groupMode else { return }
                if newMode == "all" {
                    groupMode = "all"
                    selectedGroupsBackup = selectedGroups
                    selectedGroups = allGroups
                } else {
                    groupMode = "custom"
                    selectedGroups = selectedGroupsBackup
                }
            }
        )
    }

    // MARK: - Counts

    private func count(forDefault group: String) -> Int {
        books.filter { $0.groups.contains(group) }.count
    }

    private func count(for group: CustomGroup) -> Int {
        let keys = Set(group.bookKeys)
        return books.filter { keys.contains($0.canonicalKey) }.count
    }

    private var currentlyReadingCount: Int {
        let keys = Set(currentlyReading.map(\.canonicalKey))
        return books.filter { keys.contains($0.canonicalKey) }.count
    }

    /// How many books Choose Chapter would draw from with the current picks.
    private var chosenCount: Int {
        if groupMode == "all" { return books.count }
        var keys = Set<String>()
        for group in customGroups where selectedCustomGroups.contains(group.uuid.uuidString) {
            keys.formUnion(group.bookKeys)
        }
        if includeCurrentlyReading {
            keys.formUnion(currentlyReading.map(\.canonicalKey))
        }
        let groups = Set(selectedGroups)
        return books.filter { !Set($0.groups).isDisjoint(with: groups) || keys.contains($0.canonicalKey) }.count
    }

    private func countCaption(_ n: Int) -> String {
        String(localized: "\(n) books")
    }

    var body: some View {
        NavigationStack {
            Form {

                // MARK: - MODE SELECTION
                Section {
                    Picker("Include", selection: modeBinding) {
                        Text("All Books").tag("all")
                        Text("Selected Groups").tag("custom")
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } footer: {
                    if chosenCount == 0 {
                        Text("Select at least one group to choose from.")
                            .foregroundColor(theme.warning)
                    } else {
                        Text("Choosing from \(countCaption(chosenCount))")
                    }
                }

                if groupMode == "custom" {

                    // MARK: - DEFAULT GROUPS
                    Section("Default Groups") {
                        ForEach(allGroups, id: \.self) { group in
                            Toggle(isOn: Binding(
                                get: { selectedGroups.contains(group) },
                                set: { isOn in
                                    if isOn {
                                        if !selectedGroups.contains(group) {
                                            selectedGroups.append(group)
                                        }
                                    } else {
                                        selectedGroups.removeAll { $0 == group }
                                    }
                                }
                            )) {
                                toggleLabel(DisplayName.group(group), count: count(forDefault: group))
                            }
                        }
                    }
                    .foregroundColor(theme.textPrimary)

                    // MARK: - CUSTOM GROUPS
                    Section("Custom Groups") {
                        if customGroups.isEmpty {
                            Text("No custom groups yet.")
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                        } else {
                            ForEach(customGroups) { group in
                                Toggle(isOn: Binding(
                                    get: { selectedCustomGroups.contains(group.uuid.uuidString) },
                                    set: { isOn in
                                        let id = group.uuid.uuidString
                                        if isOn {
                                            if !selectedCustomGroups.contains(id) {
                                                selectedCustomGroups.append(id)
                                            }
                                        } else {
                                            selectedCustomGroups.removeAll { $0 == id }
                                        }
                                    }
                                )) {
                                    toggleLabel(group.name, count: count(for: group))
                                }
                            }
                        }
                    }
                    .foregroundColor(theme.textPrimary)

                    // MARK: - READING LIST
                    Section("Reading List") {
                        if currentlyReading.isEmpty {
                            Text("No books in your reading list yet.")
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                        } else {
                            Toggle(isOn: $includeCurrentlyReading) {
                                toggleLabel("Books I'm currently reading", count: currentlyReadingCount)
                            }
                        }
                    }
                    .foregroundColor(theme.textPrimary)

                    // Both buttons stay put and just dim when they don't apply,
                    // so the list doesn't jump around.
                    Section {
                        Button {
                            selectedGroups = allGroups
                            selectedCustomGroups = customGroups.map { $0.uuid.uuidString }
                            includeCurrentlyReading = !currentlyReading.isEmpty
                        } label: {
                            Text("Select All")
                                .foregroundColor(allSelected ? theme.textSecondary : theme.primary)
                        }
                        .disabled(allSelected)

                        Button {
                            selectedGroups = []
                            selectedCustomGroups = []
                            includeCurrentlyReading = false
                        } label: {
                            Text("Deselect All")
                                .foregroundColor(hasAnySelection ? theme.warning : theme.textSecondary)
                        }
                        .disabled(!hasAnySelection)
                    }
                }

                // MARK: - MANAGE GROUPS
                Section {
                    NavigationLink {
                        GroupManagerView()
                    } label: {
                        Label("Manage Groups", systemImage: "rectangle.3.group")
                    }
                }
                .foregroundColor(theme.textPrimary)
            }
            .navigationTitle("Filter Books")
            .sheetCloseButton { dismiss() }
        }
    }

    /// A toggle's name with its book count underneath, so the effect of
    /// switching it on is visible before doing it.
    private func toggleLabel(_ name: String, count: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name)
            Text(countCaption(count))
                .font(.caption)
                .foregroundColor(theme.textSecondary)
        }
    }

    private var allSelected: Bool {
        selectedGroups.count >= allGroups.count
        && selectedCustomGroups.count >= customGroups.count
        && (currentlyReading.isEmpty || includeCurrentlyReading)
    }

    private var hasAnySelection: Bool {
        !selectedGroups.isEmpty || !selectedCustomGroups.isEmpty || includeCurrentlyReading
    }
}
