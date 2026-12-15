//
//  StatsComponents.swift
//  ScripturePal
//
//  Shared stat subviews used by both StatsView and HistoricalStatsView.
//

import SwiftUI
import UIKit

// MARK: - Heat colors

/// One scale for every "how many times was this read" square (the 40-day grid,
/// the per-book grid, and the legend), so they always agree. Level 0 is unread;
/// levels 1–5 step up in strength, with a clear jump between 0 and 1.
enum Heat {
    static func color(level: Int, theme: Theme) -> Color {
        switch level {
        case ...0: return theme.secondary.opacity(0.25)
        case 1:    return theme.accent.opacity(0.40)
        case 2:    return theme.accent.opacity(0.55)
        case 3:    return theme.accent.opacity(0.70)
        case 4:    return theme.accent.opacity(0.85)
        default:   return theme.accent
        }
    }
}

/// "Less ▢ ▢ ▢ ▢ ▢ ▢ More" key for the heatmaps. Decorative for VoiceOver,
/// which gets its information from the text summaries instead.
struct HeatLegend: View {
    let theme: Theme

    var body: some View {
        HStack(spacing: 4) {
            Text("Less")
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
            ForEach(0...5, id: \.self) { level in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Heat.color(level: level, theme: theme))
                    .frame(width: 10, height: 10)
            }
            Text("More")
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Empty state

/// Shown on a brand-new install, before anything has been logged.
struct StatsEmptyCard: View {
    let theme: Theme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "chart.bar.xaxis")
                .font(.title2)
                .foregroundColor(theme.primary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("No reads yet")
                    .font(.headline)
                    .foregroundColor(theme.textPrimary)
                Text("Mark a chapter as read on the Select tab, and your streaks and progress will appear here.")
                    .font(.subheadline)
                    .foregroundColor(theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .statsCardStyle(theme: theme)
    }
}

// MARK: - Shared pieces of the Year / All-Time cards

/// The four headline numbers. Sits in one row when it fits and drops to a 2×2
/// grid when large text sizes make a single row too tight.
private struct KeyNumbersRow: View {
    let totalReads: Int
    let uniqueChapters: Int
    let totalChapters: Int
    let booksCompleted: Int
    let progressFraction: Double
    let theme: Theme

    private var items: [(value: String, label: String)] {
        [
            (totalReads.formatted(), "Reads Logged"),
            ("\(uniqueChapters.formatted()) / \(totalChapters.formatted())", "Chapters Read"),
            (booksCompleted.formatted(), "Books Finished"),
            (String(format: "%.1f%%", progressFraction * 100), "Progress")
        ]
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ForEach(items.indices, id: \.self) { i in
                    if i > 0 { Divider().frame(height: 36) }
                    StatPill(value: items[i].value, label: items[i].label, theme: theme)
                }
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(items.indices, id: \.self) { i in
                    StatPill(value: items[i].value, label: items[i].label, theme: theme)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Thin track-and-fill bar. Purely visual: the number it shows is always
/// spoken by the text next to it, so VoiceOver skips the bar itself.
private struct StatsProgressBar: View {
    let fraction: Double
    let theme: Theme

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(theme.secondary.opacity(0.3))
                    .frame(height: 8)
                RoundedRectangle(cornerRadius: 4)
                    .fill(theme.accent)
                    .frame(width: geo.size.width * min(max(fraction, 0), 1), height: 8)
                    .animation(.easeOut(duration: 0.6), value: fraction)
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }
}

private struct TestamentProgressBlock: View {
    let oldTestament: (read: Int, total: Int)
    let newTestament: (read: Int, total: Int)
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TestamentProgressRow(label: "Old Testament", read: oldTestament.read, total: oldTestament.total, theme: theme)
            TestamentProgressRow(label: "New Testament", read: newTestament.read, total: newTestament.total, theme: theme)
        }
    }
}

private struct ChartHint: View {
    let theme: Theme

    var body: some View {
        Text("Press and hold a month for details")
            .font(.caption2)
            .foregroundColor(theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .center)
            // The press-and-hold gesture isn't available to VoiceOver, which
            // gets the chart's spoken summary instead.
            .accessibilityHidden(true)
    }
}

// MARK: - YearStatsCard

struct YearStatsCard: View {

    let year: Int
    let totalReads: Int
    let uniqueChapters: Int
    let totalChapters: Int
    let booksCompleted: Int
    let progressFraction: Double
    let bestMonth: (name: String, count: Int)?
    let readsByMonth: [Int: Int]
    let oldTestament: (read: Int, total: Int)
    let newTestament: (read: Int, total: Int)
    /// Name of the translation the totals are counted against.
    let translationName: String
    let theme: Theme
    /// The "press and hold" hint only needs to appear once on a long page.
    var showsChartHint: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("\(String(year)) Reading")
                .font(.headline)
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            KeyNumbersRow(
                totalReads: totalReads,
                uniqueChapters: uniqueChapters,
                totalChapters: totalChapters,
                booksCompleted: booksCompleted,
                progressFraction: progressFraction,
                theme: theme
            )

            VStack(alignment: .leading, spacing: 4) {
                StatsProgressBar(fraction: progressFraction, theme: theme)
                Text("Unique chapters read, out of \(totalChapters.formatted()) in \(translationName)")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }

            // ── Best month ───────────────────────────────────────────────────
            if let best = bestMonth {
                HStack(spacing: 4) {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundColor(theme.primary)
                        .accessibilityHidden(true)
                    Text("Best month: \(best.name) · \(best.count) chapter\(best.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                }
            }

            Divider()

            // ── Monthly bar chart ────────────────────────────────────────────
            MonthlyBarChart(readsByMonth: readsByMonth, theme: theme)
            if showsChartHint { ChartHint(theme: theme) }

            Divider()

            TestamentProgressBlock(oldTestament: oldTestament, newTestament: newTestament, theme: theme)
        }
        .statsCardStyle(theme: theme)
    }
}

// MARK: - AllTimeStatsCard

struct AllTimeStatsCard: View {

    let totalReads: Int
    let uniqueChapters: Int
    let totalChapters: Int
    let booksCompleted: Int
    let progressFraction: Double
    let bestYear: (year: Int, count: Int)?
    let mostReadBook: (name: String, count: Int)?
    let mostRecentCompletion: (name: String, date: Date)?
    let yearsActive: Int
    let readsByYear: [Int: Int]
    let oldTestament: (read: Int, total: Int)
    let newTestament: (read: Int, total: Int)
    /// Name of the translation the totals are counted against.
    let translationName: String
    let theme: Theme
    var showsChartHint: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {

            Text("All-Time Reading")
                .font(.headline)
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            KeyNumbersRow(
                totalReads: totalReads,
                uniqueChapters: uniqueChapters,
                totalChapters: totalChapters,
                booksCompleted: booksCompleted,
                progressFraction: progressFraction,
                theme: theme
            )

            VStack(alignment: .leading, spacing: 4) {
                StatsProgressBar(fraction: progressFraction, theme: theme)
                Text("Unique chapters read, out of \(totalChapters.formatted()) in \(translationName)")
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }

            // ── Highlights ───────────────────────────────────────────────────
            VStack(alignment: .leading, spacing: 6) {
                if let best = bestYear {
                    HighlightRow(
                        icon: "trophy.fill",
                        text: "Best year: \(String(best.year)) · \(best.count) chapter\(best.count == 1 ? "" : "s") read",
                        theme: theme
                    )
                }
                if let book = mostReadBook {
                    HighlightRow(
                        icon: "book.fill",
                        text: "Most read: \(book.name) · \(book.count) chapter\(book.count == 1 ? "" : "s") read",
                        theme: theme
                    )
                }
                if let recent = mostRecentCompletion {
                    HighlightRow(
                        icon: "checkmark.seal.fill",
                        text: "Most recent book: \(recent.name) · \(recent.date.formatted(date: .abbreviated, time: .omitted))",
                        theme: theme
                    )
                }
                HighlightRow(
                    icon: "calendar",
                    text: "Active across \(yearsActive) calendar year\(yearsActive == 1 ? "" : "s")",
                    theme: theme
                )
            }

            if readsByYear.count > 1 {
                Divider()

                // ── Year-over-year chart ─────────────────────────────────────
                YearlyBarChart(readsByYear: readsByYear, theme: theme)
                if showsChartHint { ChartHint(theme: theme) }
            }

            Divider()

            TestamentProgressBlock(oldTestament: oldTestament, newTestament: newTestament, theme: theme)
        }
        .statsCardStyle(theme: theme)
    }
}

// MARK: - TestamentProgressRow

/// A labeled progress bar with "read / total · pct%" for one testament.
private struct TestamentProgressRow: View {
    let label: String
    let read: Int
    let total: Int
    let theme: Theme

    private var fraction: Double { total > 0 ? Double(read) / Double(total) : 0 }
    private var percent: String { String(format: "%.0f", fraction * 100) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(theme.textPrimary)
                Spacer()
                Text("\(read.formatted()) / \(total.formatted()) · \(percent)%")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
            }

            StatsProgressBar(fraction: fraction, theme: theme)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(read) of \(total) chapters, \(percent) percent")
    }
}

// MARK: - StatPill

struct StatPill: View {
    let value: String
    let label: String
    let theme: Theme

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

// MARK: - HighlightRow

struct HighlightRow: View {
    let icon: String
    let text: String
    let theme: Theme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(theme.primary)
                .accessibilityHidden(true)
            Text(text)
                .font(.caption)
                .foregroundColor(theme.textSecondary)
        }
    }
}

// MARK: - MonthlyBarChart

struct MonthlyBarChart: View {

    let readsByMonth: [Int: Int]
    let theme: Theme

    private let monthAbbrevs = ["J","F","M","A","M","J","J","A","S","O","N","D"]
    private let monthNames = ["January","February","March","April","May","June",
                              "July","August","September","October","November","December"]
    private let maxBarHeight: CGFloat = 40
    /// Room for the month letters below the bars; grows with Dynamic Type.
    @ScaledMetric(relativeTo: .caption2) private var labelHeight: CGFloat = 16

    private var maxCount: Int { readsByMonth.values.max() ?? 1 }
    private var chartHeight: CGFloat { maxBarHeight + labelHeight }

    /// Spoken equivalent of the chart, since its bars can't be read by VoiceOver.
    private var summary: String {
        (1...12).map { "\(monthNames[$0 - 1]) \(readsByMonth[$0] ?? 0)" }.joined(separator: ", ")
    }

    /// Index (0...11) of the bar the user is currently pressing, if any.
    @State private var activeIndex: Int?

    var body: some View {
        GeometryReader { geo in
            let cellWidth = geo.size.width / 12

            HStack(alignment: .bottom, spacing: 4) {
                ForEach(1...12, id: \.self) { month in
                    let count = readsByMonth[month] ?? 0
                    let fraction = maxCount > 0 ? CGFloat(count) / CGFloat(maxCount) : 0
                    let isActive = activeIndex == month - 1
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(count > 0
                                  ? theme.accent.opacity(0.3 + 0.7 * fraction)
                                  : theme.secondary.opacity(0.25))
                            .frame(height: max(4, maxBarHeight * fraction))
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(theme.accent, lineWidth: isActive ? 2 : 0)
                            )
                            .animation(.easeOut(duration: 0.4), value: count)
                        Text(monthAbbrevs[month - 1])
                            .font(.caption2)
                            .foregroundColor(isActive ? theme.accent : theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: chartHeight, alignment: .bottom)
            // Tooltip floating above the active bar.
            .overlay(alignment: .topLeading) {
                if let idx = activeIndex {
                    BarTooltip(title: monthNames[idx],
                               count: readsByMonth[idx + 1] ?? 0,
                               theme: theme)
                        .alignmentGuide(.top) { d in d[.bottom] + 6 }
                        .alignmentGuide(.leading) { d in d.width / 2 - (CGFloat(idx) + 0.5) * cellWidth }
                        .animation(.easeOut(duration: 0.12), value: activeIndex)
                }
            }
            .contentShape(Rectangle())
            .barInspect(count: 12) { activeIndex = $0 }
        }
        .frame(height: chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reads by month")
        .accessibilityValue(summary)
    }
}

// MARK: - YearlyBarChart

struct YearlyBarChart: View {

    let readsByYear: [Int: Int]
    let theme: Theme

    private let maxBarHeight: CGFloat = 40
    @ScaledMetric(relativeTo: .caption2) private var labelHeight: CGFloat = 16

    private var sortedYears: [Int] { readsByYear.keys.sorted() }
    private var maxCount: Int { readsByYear.values.max() ?? 1 }
    private var chartHeight: CGFloat { maxBarHeight + labelHeight }

    private var summary: String {
        sortedYears.map { "\($0) \(readsByYear[$0] ?? 0)" }.joined(separator: ", ")
    }

    /// Index into `sortedYears` of the bar the user is currently pressing, if any.
    @State private var activeIndex: Int?

    var body: some View {
        let years = sortedYears
        GeometryReader { geo in
            let cellWidth = years.isEmpty ? geo.size.width : geo.size.width / CGFloat(years.count)

            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(years.enumerated()), id: \.element) { index, year in
                    let count = readsByYear[year] ?? 0
                    let fraction = maxCount > 0 ? CGFloat(count) / CGFloat(maxCount) : 0
                    let isActive = activeIndex == index
                    VStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(theme.accent.opacity(0.3 + 0.7 * fraction))
                            .frame(height: max(4, maxBarHeight * fraction))
                            .overlay(
                                RoundedRectangle(cornerRadius: 3)
                                    .stroke(theme.accent, lineWidth: isActive ? 2 : 0)
                            )
                            .animation(.easeOut(duration: 0.4), value: count)
                        Text(String(year).suffix(2).description) // e.g. "26"
                            .font(.caption2)
                            .foregroundColor(isActive ? theme.accent : theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: chartHeight, alignment: .bottom)
            .overlay(alignment: .topLeading) {
                if let idx = activeIndex, idx < years.count {
                    BarTooltip(title: String(years[idx]),
                               count: readsByYear[years[idx]] ?? 0,
                               theme: theme)
                        .alignmentGuide(.top) { d in d[.bottom] + 6 }
                        .alignmentGuide(.leading) { d in d.width / 2 - (CGFloat(idx) + 0.5) * cellWidth }
                        .animation(.easeOut(duration: 0.12), value: activeIndex)
                }
            }
            .contentShape(Rectangle())
            .barInspect(count: years.count) { activeIndex = $0 }
        }
        .frame(height: chartHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reads by year")
        .accessibilityValue(summary)
    }
}

// MARK: - Bar inspect gesture

/// A UIKit-backed press-and-hold scrub overlay that does **not** block the
/// surrounding ScrollView. It uses a `UILongPressGestureRecognizer` configured
/// to recognize *simultaneously* with the scroll view's pan: a normal swipe
/// (even starting on the chart) scrolls, and a brief deliberate hold reveals the
/// bar data, after which sliding left/right moves between bars. Reports the
/// active bar index, or `nil` when released.
private struct BarInspectOverlay: UIViewRepresentable {
    let count: Int
    var minimumPressDuration: TimeInterval = 0.2
    let onChange: (Int?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let press = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handle(_:))
        )
        press.minimumPressDuration = minimumPressDuration
        press.delegate = context.coordinator
        view.addGestureRecognizer(press)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: BarInspectOverlay
        /// The scroll view whose scrolling we paused during an active hold.
        private weak var pausedScrollView: UIScrollView?
        /// The navigation back-swipe we paused during an active hold.
        private weak var pausedPopGesture: UIGestureRecognizer?

        init(_ parent: BarInspectOverlay) { self.parent = parent }

        @objc func handle(_ gr: UILongPressGestureRecognizer) {
            guard let view = gr.view else { return }
            switch gr.state {
            case .began:
                // Hold recognized → freeze vertical scrolling and the navigation
                // back-swipe so the user can slide left/right between bars without
                // the screen moving or popping the page.
                let scrollView = enclosingScrollView(of: view)
                scrollView?.isScrollEnabled = false
                pausedScrollView = scrollView

                let popGesture = enclosingViewController(of: view)?
                    .navigationController?.interactivePopGestureRecognizer
                popGesture?.isEnabled = false
                pausedPopGesture = popGesture

                emit(gr, in: view)
            case .changed:
                // Re-assert in case SwiftUI re-enabled them between updates.
                pausedScrollView?.isScrollEnabled = false
                pausedPopGesture?.isEnabled = false
                emit(gr, in: view)
            case .ended, .cancelled, .failed:
                pausedScrollView?.isScrollEnabled = true
                pausedScrollView = nil
                pausedPopGesture?.isEnabled = true
                pausedPopGesture = nil
                parent.onChange(nil)
            default:
                break
            }
        }

        private func emit(_ gr: UILongPressGestureRecognizer, in view: UIView) {
            let width = view.bounds.width
            guard width > 0, parent.count > 0 else { return }
            let x = gr.location(in: view).x
            let cell = width / CGFloat(parent.count)
            let i = min(parent.count - 1, max(0, Int(x / cell)))
            parent.onChange(i)
        }

        private func enclosingScrollView(of view: UIView) -> UIScrollView? {
            var current = view.superview
            while let v = current {
                if let scroll = v as? UIScrollView { return scroll }
                current = v.superview
            }
            return nil
        }

        private func enclosingViewController(of view: UIView) -> UIViewController? {
            var responder: UIResponder? = view
            while let r = responder {
                if let vc = r as? UIViewController { return vc }
                responder = r.next
            }
            return nil
        }

        // Run alongside the scroll view's pan (so a normal swipe still scrolls
        // until a hold is recognized), but never alongside the navigation
        // back-swipe — while inspecting, that edge pan must not fire.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            if other is UIScreenEdgePanGestureRecognizer { return false }
            return true
        }
    }
}

private extension View {
    func barInspect(count: Int, onChange: @escaping (Int?) -> Void) -> some View {
        overlay(BarInspectOverlay(count: count, onChange: onChange))
    }
}

// MARK: - BarTooltip

/// Little callout bubble shown above a bar while the user presses it: the
/// count on top, then which month or year it belongs to.
private struct BarTooltip: View {
    let title: String
    let count: Int
    let theme: Theme

    var body: some View {
        VStack(spacing: 1) {
            Text("\(count) \(count == 1 ? "read" : "reads")")
                .font(.caption.weight(.bold))
                .foregroundColor(theme.textPrimary)
            Text(title)
                .font(.caption2)
                .foregroundColor(theme.textSecondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(theme.secondary.opacity(0.95))
                .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(theme.accent.opacity(0.5), lineWidth: 1)
        )
        .fixedSize()
        .allowsHitTesting(false)
    }
}

// MARK: - BookGridRow

struct BookGridRow: View {

    let book: Book
    let chapterCounts: [Int: Int]
    let squaresPerRow: Int
    let squareSize: CGFloat
    let gap: CGFloat
    let theme: Theme
    /// Shows a chevron after the name when the row opens the book.
    var showsChevron: Bool = false

    private var rows: [[Int]] {
        let chapters = Array(1...max(1, book.chapters))
        return stride(from: 0, to: chapters.count, by: squaresPerRow).map {
            Array(chapters[$0 ..< min($0 + squaresPerRow, chapters.count)])
        }
    }

    private var chaptersRead: Int {
        chapterCounts.filter { $0.value > 0 && $0.key <= book.chapters }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(book.name)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(theme.textSecondary)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(theme.textSecondary.opacity(0.7))
                }
            }

            VStack(alignment: .leading, spacing: gap) {
                ForEach(rows.indices, id: \.self) { rowIndex in
                    HStack(spacing: gap) {
                        ForEach(rows[rowIndex], id: \.self) { chapter in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Heat.color(level: chapterCounts[chapter] ?? 0, theme: theme))
                                .frame(width: squareSize, height: squareSize)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
        // One spoken summary instead of one silent square per chapter.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.name)
        .accessibilityValue("\(chaptersRead) of \(book.chapters) chapters read")
    }
}

// MARK: - StreakCard

struct StreakCard: View {

    let currentStreak: Int
    let currentStreakStart: Date?
    let bestStreak: Int
    let bestStreakStart: Date?
    let bestStreakEnd: Date?
    /// Whether at least one chapter has been logged today.
    let readToday: Bool
    let theme: Theme

    /// A streak is still alive (it counts from yesterday) but today hasn't
    /// been read yet, so it ends tonight unless the user reads.
    private var isAtRisk: Bool { currentStreak > 0 && !readToday }

    private func formatted(_ date: Date) -> String {
        date.formatted(date: .long, time: .omitted)
    }

    private var currentCaption: String {
        if currentStreak > 0, let start = currentStreakStart { return "Since \(formatted(start))" }
        return "Read a chapter today to start a streak"
    }

    private var bestCaption: String? {
        guard bestStreak > 0, let start = bestStreakStart, let end = bestStreakEnd else { return nil }
        return start == end ? formatted(start) : "\(formatted(start)) – \(formatted(end))"
    }

    var body: some View {
        // Top-aligned so the two sides stay row-for-row level no matter how
        // many lines each caption wraps to. Centering here would push the
        // shorter column down by half the height difference.
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 0) {

                StreakSide(
                    // Outlined flame = not secured for today yet.
                    icon: isAtRisk ? "flame" : "flame.fill",
                    days: currentStreak,
                    title: "Current Streak",
                    caption: currentCaption,
                    isActive: currentStreak > 0,
                    theme: theme
                )

                // Nudged down to sit against the numbers, since the HStack no
                // longer centers it.
                Divider().frame(height: 70).padding(.top, 10)

                StreakSide(
                    icon: "trophy.fill",
                    days: bestStreak,
                    title: "Best Streak",
                    caption: bestCaption,
                    isActive: true,
                    theme: theme
                )
            }

            if isAtRisk {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundColor(theme.warning)
                        .accessibilityHidden(true)
                    Text("Read a chapter today to keep your \(currentStreak)-day streak going.")
                        .font(.footnote.weight(.medium))
                        .foregroundColor(theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(theme.warning.opacity(0.15))
                )
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 8)
        .statsCardStyle(theme: theme)
        .animation(.easeInOut(duration: 0.25), value: isAtRisk)
    }
}

/// One half of the streak card: icon, "12 days", title, and a date caption.
private struct StreakSide: View {
    let icon: String
    let days: Int
    let title: String
    let caption: String?
    let isActive: Bool
    let theme: Theme

    /// Scales the big number with Dynamic Type.
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 48

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(isActive ? theme.primary : theme.secondary.opacity(0.5))
                    .accessibilityHidden(true)
                (Text("\(days)")
                    .font(.system(size: numberSize, weight: .bold, design: .rounded))
                    .foregroundColor(isActive ? theme.textPrimary : theme.secondary.opacity(0.5))
                 + Text(days == 1 ? " day" : " days")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(theme.textSecondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundColor(theme.textSecondary)

            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - RecentActivityCard

struct RecentActivityCard: View {

    /// 40 read counts, index 0 = oldest day, index 39 = today
    let dailyCounts: [Int]
    let totalReads: Int
    let activeDays: Int
    let bestDay: Int
    let theme: Theme

    private let columns = 8
    private let squareSize: CGFloat = 13
    private let gap: CGFloat = 2

    private var maxCount: Int { dailyCounts.max() ?? 1 }

    /// Buckets a day's count into the shared 0–5 heat scale, relative to the busiest day.
    private func color(for count: Int) -> Color {
        guard count > 0, maxCount > 0 else { return Heat.color(level: 0, theme: theme) }
        let level = max(1, Int((5 * Double(count) / Double(maxCount)).rounded(.up)))
        return Heat.color(level: level, theme: theme)
    }

    /// dailyCounts split into rows of `columns`
    private var rows: [[Int]] {
        stride(from: 0, to: dailyCounts.count, by: columns).map {
            Array(dailyCounts[$0 ..< min($0 + columns, dailyCounts.count)])
        }
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 4) {
            Text("Last 40 Days")
                .font(.headline.weight(.semibold))
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            HStack(alignment: .top, spacing: 14) {

                // ── Left: day grid ───────────────────────────────────────────────
                VStack(alignment: .leading, spacing: gap) {
                    ForEach(rows.indices, id: \.self) { rowIndex in
                        HStack(spacing: gap) {
                            ForEach(rows[rowIndex].indices, id: \.self) { colIndex in
                                let count = rows[rowIndex][colIndex]
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(color(for: count))
                                    .frame(width: squareSize, height: squareSize)
                            }
                        }
                    }
                    // The stats beside the grid carry the same information in
                    // text, so VoiceOver skips the squares.
                    .accessibilityHidden(true)

                    HeatLegend(theme: theme)
                        .padding(.top, 4)
                }
                .padding(.vertical)

                Divider()

                // ── Right: stats ─────────────────────────────────────────────────
                VStack(alignment: .leading, spacing: 8) {

                    ActivityStatRow(
                        icon: "book.closed.fill",
                        label: "Total Reads",
                        value: "\(totalReads)",
                        theme: theme
                    )

                    ActivityStatRow(
                        icon: "calendar.badge.checkmark",
                        label: "Active Days",
                        value: "\(activeDays) / 40",
                        theme: theme
                    )

                    ActivityStatRow(
                        icon: "star.fill",
                        label: "Best Day",
                        value: bestDay == 0 ? "—" : "\(bestDay)",
                        theme: theme
                    )

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
            }
        }
        .statsCardStyle(theme: theme)

    }
}

// MARK: - ActivityStatRow

private struct ActivityStatRow: View {
    let icon: String
    let label: String
    let value: String
    let theme: Theme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(theme.primary)
                .frame(width: 14)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.textPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

// MARK: - Card style helper

extension View {
    func statsCardStyle(theme: Theme) -> some View {
        self
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .fill(theme.secondary.opacity(0.15))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Metrics.cardRadius)
                    .stroke(theme.secondary.opacity(0.9), lineWidth: 1)
            )
    }
}
