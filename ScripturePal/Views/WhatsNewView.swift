//
//  WhatsNewView.swift
//  ScripturePal
//
//  One-time "What's new" card shown to existing users after an update (see
//  WhatsNew for who sees it). Two steps in one card: the highlights, then an
//  optional nudge to turn on reminders. The backdrop isn't tappable, so the
//  card is only closed from its own buttons.
//

import SwiftUI

struct WhatsNewView: View {
    let onClose: () -> Void

    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @AppStorage("remindersEnabled") private var remindersEnabled = false
    @AppStorage("reminderTimes") private var timesJSON = "[]"

    private enum Step { case highlights, reminders }
    @State private var step: Step = .highlights

    /// Drives the card's scale-in; the backdrop only fades (see NextBookPromptView).
    @State private var appeared = false

    private var theme: Theme { themeManager.current }

    private var timeBinding: Binding<ReminderTime> {
        Binding(
            get: { ReminderPlanner.decode(timesJSON).first ?? .defaultEvening },
            set: { timesJSON = ReminderPlanner.encode([$0]) }
        )
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            // Scrolls only when the card doesn't fit (large text, landscape).
            GeometryReader { proxy in
                ScrollView {
                    card
                        .padding(.horizontal, 24)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .onAppear {
            if reduceMotion {
                appeared = true
            } else {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { appeared = true }
            }
        }
    }

    private var card: some View {
        VStack(spacing: 18) {
            switch step {
            case .highlights: highlights
            case .reminders:  reminders
            }
        }
        .padding(22)
        .frame(maxWidth: 380)
        .background(RoundedRectangle(cornerRadius: 24).fill(theme.background))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(theme.secondary.opacity(0.9), lineWidth: 1))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
        .scaleEffect(reduceMotion || appeared ? 1 : 0.92)
        // Modal for VoiceOver; the two-finger "Z" escape closes the card.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
    }

    // MARK: Step 1

    private var highlights: some View {
        VStack(spacing: 18) {
            Text("What's new in 1.2")
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundColor(theme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 16) {
                feature("square.grid.2x2.fill", "Widgets",
                        "Your streak on your Home Screen. Long-press it to add one.")
                feature("bell.badge.fill", "Reminders",
                        "A daily nudge, skipped when you've already read.")
                feature("globe", "Spanish",
                        "ScripturePal now speaks Spanish, with new Spanish Bible options.")
                feature("sparkles", "And more",
                        "Plus a bunch of polish.")
            }

            Button {
                Haptics.selectionChanged()
                // Already opted in (e.g. through Settings): nothing left to ask.
                if remindersEnabled { onClose() } else { go(.reminders) }
            } label: {
                Text(remindersEnabled ? "Done" : "Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .glassProminentOrFallback(tint: theme.primary)
        }
    }

    private func feature(_ symbol: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundColor(theme.primary)
                .frame(width: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(theme.textPrimary)
                Text(detail)
                    .font(.subheadline)
                    .foregroundColor(theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Step 2

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Want a daily nudge?")
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundColor(theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("A short reminder at a time you choose, only if you haven't logged a read yet today. You can change this any time in Settings.")
                .font(.subheadline)
                .foregroundColor(theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 12) {
                ReminderToggleRow(theme: theme)
                if remindersEnabled {
                    Divider()
                    ReminderTimePickerRow(time: timeBinding)
                }
            }
            .foregroundColor(theme.textPrimary)
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 14).fill(theme.secondary.opacity(0.15)))

            // "Done" with the toggle off is the way to skip.
            Button {
                Haptics.selectionChanged()
                onClose()
            } label: {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
            .glassProminentOrFallback(tint: theme.primary)
        }
    }

    private func go(_ next: Step) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { step = next }
    }
}

#Preview {
    WhatsNewView(onClose: {})
        .environmentObject(ThemeManager())
}
