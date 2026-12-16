//
//  SettingsView.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 11/21/25.
//

import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @AppStorage("selectedTradition") var selectedTradition = BibleDefaults.tradition()
    @AppStorage("selectedTranslation") var selectedTranslation = BibleDefaults.translation()
    @AppStorage("selectedTheme") var selectedTheme = "parchment"
    @AppStorage("themePreference") private var themePreference: ThemePreference = .system
    /// Whether finishing a book offers to start the next one. On by default.
    @AppStorage("suggestNextBook") var suggestNextBook = true
    /// Whether the Selector screen lists recently selected chapters. On by default.
    @AppStorage("showRecentSelections") var showRecentSelections = true
    @AppStorage("remindersEnabled") private var remindersEnabled = false
    /// JSON-encoded `[ReminderTime]` (see ReminderPlanner).
    @AppStorage("reminderTimes") private var reminderTimesJSON = "[]"
    @StateObject var bible = BibleManager()

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var themeManager: ThemeManager

    @Query private var records: [ReadingRecord]
    @Query private var completions: [BookCompletion]
    @Query private var sessions: [CurrentlyReading]

    @State private var showingClearAlert = false
    @State private var justCleared = false

    /// Scales the theme swatches with Dynamic Type.
    @ScaledMetric(relativeTo: .body) private var swatchScale: CGFloat = 1

    private var theme: Theme { themeManager.current }

    private let traditionOrder = ["Catholic", "Orthodox", "Protestant"]

    private var categorizedTranslations: [String: [String]] {
        let all = bible.sortedTranslationNames(bible.data.map { Array($0.translations.keys) } ?? [])
        return Dictionary(grouping: all, by: { bible.tradition(of: $0) })
    }

    /// One picker for both choices: picking a translation also records which
    /// tradition it belongs to.
    private var translationBinding: Binding<String> {
        Binding(
            get: { selectedTranslation },
            set: { name in
                selectedTranslation = name
                selectedTradition = bible.tradition(of: name)
            }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                translationSection
                groupsSection
                themeSection
                generalSection
                remindersSection
                historySection
                aboutSection
            }
            .navigationTitle("Settings")
            .sheetCloseButton { dismiss() }
        }
    }

    // MARK: - Translation

    private var translationSection: some View {
        Section {
            Picker("Translation", selection: translationBinding) {
                ForEach(traditionOrder, id: \.self) { tradition in
                    if let names = categorizedTranslations[tradition], !names.isEmpty {
                        Section(DisplayName.tradition(tradition)) {
                            ForEach(names, id: \.self) { name in
                                Text(name).tag(name)
                            }
                        }
                    }
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("Translation")
        } footer: {
            Text(translationFooter)
        }
        .foregroundColor(theme.textPrimary)
    }

    /// What the chosen translation contains, plus the reassurance that matters
    /// when switching: progress is tracked per book, not per translation.
    private var translationFooter: String {
        let books = bible.books(for: selectedTranslation)
        let chapters = books.reduce(0) { $0 + $1.chapters }
        var text = String(localized: "\(books.count) books · \(chapters.formatted()) chapters.") + " "
        text += String(localized: "Translations can differ in which books they include and how chapters are numbered.") + " "
        if bible.tradition(of: selectedTranslation) == "Protestant" {
            text += String(localized: "Most Protestant translations in the same language share the same books and numbering.") + " "
        }
        text += String(localized: "Your reading history stays with you if you switch.")
        return text
    }

    // MARK: - Groups

    private var groupsSection: some View {
        Section(header: Text("Groups")) {
            NavigationLink {
                GroupManagerView()
            } label: {
                Label("Manage Groups", systemImage: "rectangle.3.group")
            }
        }
        .foregroundColor(theme.textPrimary)
    }

    // MARK: - Appearance & theme

    private var themeSection: some View {
        Section(header: Text("Appearance")) {
            Picker("Appearance", selection: $themePreference) {
                ForEach(ThemePreference.allCases, id: \.self) { preference in
                    Text(preference.title).tag(preference)
                }
            }
            .pickerStyle(.segmented)

            ForEach(AppTheme.allCases, id: \.self) { appTheme in
                let isSelected = appTheme.rawValue == selectedTheme
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        themeManager.setBaseTheme(appTheme, systemScheme: colorScheme)
                    }
                } label: {
                    HStack(spacing: 10) {
                        Text(appTheme.displayName)
                            .foregroundColor(theme.textPrimary)
                        Spacer(minLength: 8)
                        ThemeSwatch(appTheme: appTheme, colorScheme: colorScheme, scale: swatchScale)
                        // Fixed slot so swatches line up whether or not a row is selected.
                        Image(systemName: "checkmark")
                            .foregroundColor(theme.primary)
                            .opacity(isSelected ? 1 : 0)
                            .frame(width: 20)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(appTheme.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .foregroundColor(theme.textPrimary)
    }

    // MARK: - General

    private var generalSection: some View {
        Section(header: Text("General")) {
            Toggle(isOn: $showRecentSelections) {
                toggleLabel(String(localized: "Show Recent Chapters"),
                            detail: String(localized: "Lists your latest chosen chapters under Choose Chapter."))
            }
            .tint(theme.primary)

            Toggle(isOn: $suggestNextBook) {
                toggleLabel(String(localized: "Suggest Next Book"),
                            detail: String(localized: "Offers to start the next book after you finish one."))
            }
            .tint(theme.primary)
        }
        .foregroundColor(theme.textPrimary)
    }

    // MARK: - Reminders

    private var reminderTimes: Binding<[ReminderTime]> {
        Binding(
            get: { ReminderPlanner.decode(reminderTimesJSON) },
            set: { reminderTimesJSON = ReminderPlanner.encode($0) }
        )
    }

    private var remindersSection: some View {
        Section(header: Text("Reminders")) {
            ReminderToggleRow(theme: theme, detail: String(localized: "Get a nudge at the times you choose. It's skipped if you've already logged a read today."))

            if remindersEnabled {
                let times = reminderTimes
                ForEach(times.wrappedValue.indices, id: \.self) { index in
                    ReminderTimePickerRow(time: Binding(
                        get: { index < times.wrappedValue.count ? times.wrappedValue[index] : .defaultEvening },
                        set: { newValue in
                            var all = times.wrappedValue
                            guard index < all.count else { return }
                            all[index] = newValue
                            times.wrappedValue = all
                        }
                    ))
                    .deleteDisabled(times.wrappedValue.count <= 1)
                }
                .onDelete { offsets in
                    var all = times.wrappedValue
                    all.remove(atOffsets: offsets)
                    if !all.isEmpty { times.wrappedValue = all }
                }

                if times.wrappedValue.count < ReminderPlanner.maxTimes {
                    Button {
                        var all = times.wrappedValue
                        all.append(.defaultEvening)
                        times.wrappedValue = all
                    } label: {
                        Label("Add time", systemImage: "plus.circle")
                    }
                    .foregroundColor(theme.primary)
                }
            }
        }
        .foregroundColor(theme.textPrimary)
        // Any change reschedules right away rather than waiting for the app to background.
        .onChange(of: reminderTimesJSON) { Task { await AppSync.refresh(context: modelContext) } }
    }

    private func toggleLabel(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
        }
    }

    // MARK: - Reading history

    private var historySection: some View {
        Section {
            Button {
                showingClearAlert = true
            } label: {
                HStack {
                    Spacer()
                    Text("Clear Reading History")
                        .foregroundColor(records.isEmpty && completions.isEmpty ? theme.textSecondary : theme.warning)
                    Spacer()
                }
            }
            .disabled(records.isEmpty && completions.isEmpty)
        } header: {
            Text("Reading History")
        } footer: {
            if justCleared {
                Text("Reading history cleared.")
            } else if records.isEmpty && completions.isEmpty {
                Text("Nothing to clear yet.")
            }
        }
        .foregroundColor(theme.textPrimary)
        .alert("Clear Reading History?", isPresented: $showingClearAlert) {
            Button("Delete History", role: .destructive) { clearHistory() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This deletes \(String(localized: "\(records.count) logged reads")) and \(String(localized: "\(completions.count) finished books")). It can't be undone.")
        }
    }

    private func clearHistory() {
        try? modelContext.delete(model: ReadingRecord.self)
        try? modelContext.delete(model: BookCompletion.self)
        // Finished sessions have no completion to point at any more, so they
        // go back to in-progress (same rule as deleting a completion).
        for session in sessions { session.completed = false }
        Haptics.chapterLogged()
        justCleared = true
        Task {
            try? await Task.sleep(for: .seconds(4))
            justCleared = false
        }
    }

    // MARK: - About

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    private var aboutSection: some View {
        Section {
            HStack {
                Text("Version")
                Spacer()
                Text(versionText)
                    .foregroundColor(theme.textSecondary)
            }
            .accessibilityElement(children: .combine)

            if let url = URL(string: "https://apps.apple.com/app/id6782519703?action=write-review") {
                Link(destination: url) {
                    HStack {
                        Label("Rate ScripturePal", systemImage: "star")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(theme.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
            }
        } header: {
            Text("About")
        } footer: {
            Text("Your reading history is stored only on this device. ScripturePal doesn't collect or share your data.")
        }
        .foregroundColor(theme.textPrimary)
    }
}

// MARK: - ThemeSwatch

/// A connected strip of a theme's representative colors, shown beside its name.
private struct ThemeSwatch: View {
    let appTheme: AppTheme
    let colorScheme: ColorScheme
    /// Dynamic Type multiplier, so the strip grows with text.
    var scale: CGFloat = 1

    private var colors: [Color] {
        let theme = (colorScheme == .dark ? appTheme.dark : appTheme.light).theme
        return [theme.primary, theme.secondary, theme.background, theme.accent, theme.warning]
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Rectangle()
                    .fill(color)
                    .frame(width: 14 * min(scale, 1.6), height: 16 * min(scale, 1.6))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .overlay(
            RoundedRectangle(cornerRadius: 3)
                .stroke(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
    }
}

enum ThemePreference: String, CaseIterable {
    case system
    case light
    case dark

    var title: String {
        switch self {
        case .system: return String(localized: "System")
        case .light: return String(localized: "Light")
        case .dark: return String(localized: "Dark")
        }
    }

    /// The style to force on every window, or `.unspecified` to follow the device.
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}


#Preview {
    SettingsView()
        .environmentObject(ThemeManager())

}
