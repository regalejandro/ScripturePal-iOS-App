//
//  OnboardingView.swift
//  ScripturePal
//
//  First-launch welcome flow: a couple of feature highlight pages, then one
//  translation page (grouped by tradition, like Settings) → theme selection. Writes straight into the same AppStorage keys Settings
//  uses, so choices made here are the real app settings, not a staged copy.
//

import SwiftUI
import SwiftData

struct OnboardingView: View {

    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @AppStorage("selectedTradition") private var selectedTradition = BibleDefaults.tradition()
    @AppStorage("selectedTranslation") private var selectedTranslation = BibleDefaults.translation()

    @StateObject private var bible = BibleManager()
    @State private var pageIndex = 0
    @Environment(\.modelContext) private var modelContext

    private var theme: Theme { themeManager.current }

    private enum Step {
        case welcome, features, translation, theme, reminders
    }

    private var categorizedTranslations: [String: [String]] {
        let all = bible.sortedTranslationNames(bible.data.map { Array($0.translations.keys) } ?? [])
        return Dictionary(grouping: all, by: { bible.tradition(of: $0) })
    }

    private let steps: [Step] = [.welcome, .features, .translation, .theme, .reminders]

    private var clampedIndex: Int {
        min(pageIndex, steps.count - 1)
    }

    private var isLastStep: Bool {
        clampedIndex == steps.count - 1
    }

    var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            // Capped width + centered, same margin convention as the rest
            // of the app's iPad layouts (Stats, Library, BookDetail).
            VStack(spacing: 0) {
                GeometryReader { proxy in
                    ScrollView {
                        page
                            .padding(.horizontal, 28)
                            .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .transition(.opacity)
                .id(clampedIndex)
                // Swipe between pages. Off on the theme page, where a sideways
                // drag scrolls the swatch row instead.
                .simultaneousGesture(
                    DragGesture(minimumDistance: 40)
                        .onEnded { value in
                            guard steps[clampedIndex] != .theme,
                                  abs(value.translation.width) > abs(value.translation.height) * 2
                            else { return }
                            if value.translation.width < 0, !isLastStep { goNext() }
                            else if value.translation.width > 0 { goBack() }
                        }
                )

                // Page dots.
                HStack(spacing: 6) {
                    ForEach(steps.indices, id: \.self) { i in
                        Capsule()
                            .fill(i == clampedIndex ? theme.primary : theme.secondary.opacity(0.5))
                            .frame(width: i == clampedIndex ? 18 : 6, height: 6)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: clampedIndex)
                .padding(.bottom, 18)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(clampedIndex + 1) of \(steps.count)")

                // Navigation.
                HStack {
                    if clampedIndex > 0 {
                        Button("Back") { goBack() }
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(theme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    Spacer()
                    Button(isLastStep ? String(localized: "Get Started") : String(localized: "Next")) { goNext() }
                        .font(.subheadline.weight(.semibold))
                        .frame(minWidth: 100)
                        .padding(.vertical, 10)
                        .glassProminentOrFallback(tint: theme.primary)
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(.easeInOut(duration: 0.25), value: clampedIndex)
    }

    @ViewBuilder private var page: some View {
        switch steps[clampedIndex] {
        case .welcome:
            WelcomePage(theme: theme)
        case .features:
            FeaturesPage(theme: theme)
        case .translation:
            TranslationPage(
                selectedTranslation: $selectedTranslation,
                selectedTradition: $selectedTradition,
                groups: translationGroups,
                bible: bible,
                theme: theme
            )
        case .theme:
            ThemePage(themeManager: themeManager, colorScheme: colorScheme)
        case .reminders:
            RemindersPage(theme: theme)
        }
    }

    private let traditionOrder = ["Catholic", "Orthodox", "Protestant"]

    private var translationGroups: [(tradition: String, names: [String])] {
        traditionOrder.compactMap { tradition in
            guard let names = categorizedTranslations[tradition], !names.isEmpty else { return nil }
            return (tradition, names)
        }
    }

    private func goNext() {
        Haptics.selectionChanged()
        if isLastStep {
            // Schedules the first reminder if the user turned them on.
            Task { await AppSync.refresh(context: modelContext) }
            hasCompletedOnboarding = true
        } else {
            pageIndex = clampedIndex + 1
        }
    }

    private func goBack() {
        pageIndex = max(clampedIndex - 1, 0)
    }
}

// MARK: - WelcomePage

private struct WelcomePage: View {
    let theme: Theme

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "book.closed.fill")
                .font(.system(size: 60, weight: .medium))
                .foregroundColor(theme.primary)
                .accessibilityHidden(true)
            Text("Welcome to ScripturePal")
                .font(.system(.largeTitle, design: .serif).weight(.bold))
                .foregroundColor(theme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("Your reading and study companion that helps you read scripture daily, track progress, and build a lasting relationship with The Word.")
                .font(.body)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
            Text("Setup takes about a minute.")
                .font(.footnote)
                .foregroundColor(theme.textSecondary)
                .padding(.top, 4)
            Spacer()
            Spacer()
        }
    }
}

// MARK: - FeaturesPage

private struct FeaturesPage: View {
    let theme: Theme

    private let features: [(icon: String, title: String, description: String)] = [
        ("rays", String(localized: "Pick a Chapter"), String(localized: "Get a single chapter chosen for you, so you always know where to start.")),
        ("book.closed.fill", String(localized: "Track Your Reading"), String(localized: "Mark a book as Currently Reading and watch its chapters fill in as you go.")),
        ("flame.fill", String(localized: "Build a Streak"), String(localized: "See your daily activity and progress add up over time.")),
        ("paintpalette.fill", String(localized: "Make It Yours"), String(localized: "Pick a theme that feels like home — change it anytime."))
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            Text("A Few Highlights")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundColor(theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 20) {
                ForEach(features, id: \.title) { feature in
                    HStack(spacing: 14) {
                        Image(systemName: feature.icon)
                            .font(.title2)
                            .foregroundColor(theme.primary)
                            .frame(width: 30)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(feature.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(theme.textPrimary)
                            Text(feature.description)
                                .font(.caption)
                                .foregroundColor(theme.textSecondary)
                        }
                    }
                }
            }
            Spacer()
            Spacer()
        }
    }
}

// MARK: - TranslationPage

/// One page for both choices, mirroring Settings: translations grouped under
/// their tradition. Picking one also records its tradition.
private struct TranslationPage: View {
    @Binding var selectedTranslation: String
    @Binding var selectedTradition: String
    let groups: [(tradition: String, names: [String])]
    let bible: BibleManager
    let theme: Theme

    private func detail(for translation: String) -> String {
        let books = bible.books(for: translation)
        let chapters = books.reduce(0) { $0 + $1.chapters }
        return String(localized: "\(books.count) books · \(chapters.formatted()) chapters")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("Choose a Translation")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("Translations differ in which books they include. Your reading history carries over if you switch later in Settings.")
                .font(.caption)
                .foregroundColor(theme.textSecondary)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(groups, id: \.tradition) { group in
                    Text(DisplayName.tradition(group.tradition))
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(theme.textSecondary)
                        .padding(.top, 6)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(group.names, id: \.self) { translation in
                        SelectableRow(
                            title: translation,
                            subtitle: detail(for: translation),
                            isSelected: selectedTranslation == translation,
                            theme: theme
                        ) {
                            Haptics.selectionChanged()
                            selectedTranslation = translation
                            selectedTradition = group.tradition
                        }
                    }
                }
            }
            Spacer()
            Spacer()
        }
    }
}

// MARK: - SelectableRow

/// Tappable card used by the translation page.
private struct SelectableRow: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let theme: Theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(theme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(theme.primary)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? theme.primary.opacity(0.12) : theme.secondary.opacity(0.15))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? theme.primary : theme.secondary.opacity(0.9), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - RemindersPage

/// Optional last step: opt in to a daily reminder. Off by default; the system
/// permission prompt only appears if the user turns the toggle on.
private struct RemindersPage: View {
    let theme: Theme

    @AppStorage("remindersEnabled") private var enabled = false
    @AppStorage("reminderTimes") private var timesJSON = "[]"

    private var timeBinding: Binding<ReminderTime> {
        Binding(
            get: { ReminderPlanner.decode(timesJSON).first ?? .defaultEvening },
            // Onboarding edits a single time; Settings holds the rest.
            set: { timesJSON = ReminderPlanner.encode([$0]) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Text("Want a daily nudge?")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("A short reminder at a time you choose, only if you haven't logged a read yet today. You can change this any time in Settings.")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)

            VStack(spacing: 12) {
                ReminderToggleRow(theme: theme)
                if enabled {
                    Divider()
                    ReminderTimePickerRow(time: timeBinding)
                }
            }
            .foregroundColor(theme.textPrimary)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(theme.secondary.opacity(0.15)))

            Spacer()
            Spacer()
        }
    }
}

// MARK: - ThemePage

private struct ThemePage: View {
    @ObservedObject var themeManager: ThemeManager
    let colorScheme: ColorScheme

    @AppStorage("selectedTheme") private var selectedThemeRaw = AppTheme.parchment.rawValue

    private var theme: Theme { themeManager.current }

    var body: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 4)
            Text("Pick a Theme")
                .font(.system(.title, design: .serif).weight(.bold))
                .foregroundColor(theme.textPrimary)
            Text("Your selected theme will apply across the entire app and may be changed at any time")
                .font(.caption)
                .foregroundColor(theme.textSecondary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            ThemeMockupPreview(theme: theme)
                .padding(.top, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(AppTheme.allCases, id: \.self) { appTheme in
                        Button {
                            Haptics.selectionChanged()
                            withAnimation(.easeInOut(duration: 0.25)) {
                                themeManager.setBaseTheme(appTheme, systemScheme: colorScheme)
                            }
                        } label: {
                            VStack(spacing: 6) {
                                MiniSwatch(appTheme: appTheme, colorScheme: colorScheme)
                                Text(appTheme.displayName)
                                    .font(.caption2.weight(.medium))
                                    .foregroundColor(theme.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(appTheme.rawValue == selectedThemeRaw ? theme.primary.opacity(0.15) : Color.clear)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        appTheme.rawValue == selectedThemeRaw ? theme.primary : theme.secondary.opacity(0.5),
                                        lineWidth: appTheme.rawValue == selectedThemeRaw ? 1.5 : 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(appTheme.displayName)
                        .accessibilityAddTraits(appTheme.rawValue == selectedThemeRaw ? .isSelected : [])
                    }
                }
                .padding(.leading, 4)
                // Extra room so the last swatch can scroll clear of the fade below.
                .padding(.trailing, 40)
                .padding(.vertical, 4)
            }
            // Fade the trailing edge so it's clear the row scrolls.
            .mask(
                HStack(spacing: 0) {
                    Rectangle()
                    LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 36)
                }
            )
            Spacer()
        }
    }
}

// MARK: - MiniSwatch

private struct MiniSwatch: View {
    let appTheme: AppTheme
    let colorScheme: ColorScheme

    private var colors: [Color] {
        let t = (colorScheme == .dark ? appTheme.dark : appTheme.light).theme
        return [t.primary, t.secondary, t.background, t.accent]
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
                Rectangle().fill(color).frame(width: 12, height: 28)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - ThemeMockupPreview

/// A small, representative slice of the app's real screens — a library book
/// card, a streak card, and a last-40-days activity grid — so switching
/// themes here shows exactly how they'll look in context.
private struct ThemeMockupPreview: View {
    let theme: Theme

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                MockBookCard(theme: theme)
                MockStreakCard(theme: theme)
            }
            MockActivityGrid(theme: theme)
        }
        .accessibilityHidden(true)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .fill(theme.background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Metrics.cardRadius)
                .stroke(theme.secondary.opacity(0.9), lineWidth: 1)
        )
    }
}

/// Mirrors LibraryView's BookTile, including its accent notch.
private struct MockBookCard: View {
    let theme: Theme

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "book.closed.fill")
                .font(.title3)
                .foregroundColor(theme.primary)
            Text("Genesis")
                .font(.caption.weight(.semibold))
                .foregroundColor(theme.textPrimary)
            Text("50 chapters")
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(theme.secondary.opacity(0.18)))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius).stroke(theme.secondary.opacity(0.9), lineWidth: 1))
        .overlay(alignment: .top) {
            // Slim accent cap, same as the real BookTile.
            RoundedRectangle(cornerRadius: 2)
                .fill(theme.accent.opacity(0.8))
                .frame(width: 24, height: 4)
                .padding(.top, 7)
        }
    }
}

/// Mirrors StatsComponents' StreakCard: flame to the left of the number.
private struct MockStreakCard: View {
    let theme: Theme

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "flame.fill")
                    .font(.title3)
                    .foregroundColor(theme.primary)
                Text("12")
                    .font(.title2.weight(.bold))
                    .foregroundColor(theme.textPrimary)
            }
            Text("day streak")
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: Metrics.cardRadius).fill(theme.secondary.opacity(0.18)))
        .overlay(RoundedRectangle(cornerRadius: Metrics.cardRadius).stroke(theme.secondary.opacity(0.9), lineWidth: 1))
    }
}

/// Mirrors StatsComponents' RecentActivityCard grid: 8 columns, accent
/// intensity scaled by count.
private struct MockActivityGrid: View {
    let theme: Theme

    // A fixed, representative spread of 40 fake daily counts (oldest first).
    private let dailyCounts: [Int] = [
        0, 0, 1, 0, 2, 1, 0, 0,
        1, 3, 2, 0, 1, 0, 0, 2,
        0, 1, 1, 4, 2, 0, 1, 0,
        3, 2, 1, 0, 0, 1, 2, 3,
        1, 0, 2, 4, 3, 2, 1, 3
    ]

    private let columns = 8
    private let squareSize: CGFloat = 12
    private let gap: CGFloat = 3

    private var maxCount: Int { dailyCounts.max() ?? 1 }

    private func color(for count: Int) -> Color {
        guard count > 0, maxCount > 0 else { return theme.secondary.opacity(0.2) }
        let intensity = 0.25 + 0.75 * (CGFloat(count) / CGFloat(maxCount))
        return theme.accent.opacity(intensity)
    }

    private var rows: [[Int]] {
        stride(from: 0, to: dailyCounts.count, by: columns).map {
            Array(dailyCounts[$0 ..< min($0 + columns, dailyCounts.count)])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: gap) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: gap) {
                    ForEach(rows[rowIndex].indices, id: \.self) { colIndex in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(color(for: rows[rowIndex][colIndex]))
                            .frame(width: squareSize, height: squareSize)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

// MARK: - Preview

#Preview {
    OnboardingView()
        .environmentObject(ThemeManager())
}
