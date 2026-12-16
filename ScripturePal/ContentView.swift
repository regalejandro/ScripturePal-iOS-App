//
//  ContentView.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 11/17/25.
//

import SwiftUI
import SwiftData

struct ContentView: View {

    @EnvironmentObject var themeManager: ThemeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    @AppStorage("lastSeenVersion") private var lastSeenVersion = ""
    @State private var showWhatsNew = false

    @State private var selection = 0
    @State private var reveal: RevealItem?

    /// Owned here so the "start the next book?" popup survives BookDetailView
    /// being popped by "Done Reading".
    @StateObject private var nextBookPrompt = NextBookPrompt()

    /// Confetti for finishing a book; drawn above everything below.
    @StateObject private var confetti = ConfettiTrigger()

    var body: some View {
        ZStack {
            TabView(selection: $selection) {

                SelectorView(onReveal: { chapter, translation in
                    reveal = RevealItem(chapter: chapter, translation: translation)
                })
                    .tabItem {
                        Label("Select", systemImage: "rays")
                    }
                    .tag(0)

                LibraryView()
                    .tabItem {
                        Label("Library", systemImage: selection == 1 ? "books.vertical.fill" : "books.vertical")
                            .environment(\.symbolVariants, .none)
                    }
                    .tag(1)

                StatsView()
                    .tabItem {
                        Label("Stats", systemImage: selection == 2 ? "chart.bar.fill" : "chart.bar")
                            .environment(\.symbolVariants, .none)
                    }
                    .tag(2)
            }
            .tint(themeManager.current.primary)
            .environmentObject(nextBookPrompt)
            .environmentObject(confetti)

            // Full-screen chapter reveal rendered in-hierarchy
            if let reveal {
                ChapterRevealView(
                    chapter: reveal.chapter,
                    translation: reveal.translation,
                    onDismiss: { self.reveal = nil }
                )
                .transition(.opacity)
                .zIndex(1)
            }

            // "Start the next book?" popup, above everything else.
            if let next = nextBookPrompt.pending {
                NextBookPromptView(
                    book: next,
                    finishedBookName: nextBookPrompt.finishedBookName,
                    onClose: { nextBookPrompt.dismiss() }
                )
                // Plain fade: the dimming backdrop is part of this view, and
                // scaling it would show its edges sliding in as a rectangle.
                // The card does its own scale-in from inside.
                .transition(.opacity)
                .zIndex(2)
            }

            // One-time "What's new" card for existing users after an update.
            if showWhatsNew {
                WhatsNewView(onClose: { showWhatsNew = false })
                    .transition(.opacity)
                    .zIndex(2)
            }

            ConfettiOverlay(
                trigger: confetti,
                colors: [
                    themeManager.current.primary,
                    themeManager.current.accent,
                    themeManager.current.secondary,
                    themeManager.current.warning,
                    themeManager.current.textSecondary
                ]
            )
            .zIndex(3)
        }
        .animation(.easeInOut(duration: 0.3), value: reveal?.id)
        .animation(.easeInOut(duration: 0.25), value: nextBookPrompt.pending?.canonicalKey)
        .animation(.easeInOut(duration: 0.25), value: showWhatsNew)
        .onAppear {
            themeManager.apply(systemScheme: colorScheme)
        }
        .onChange(of: colorScheme) {
            themeManager.apply(systemScheme: colorScheme)
        }
        // Keep the widget snapshot and reminders in step with the data; always
        // runs before the user can see the Home Screen (see AppSync).
        .task {
            checkWhatsNew()
            await AppSync.refresh(context: modelContext)
        }
        .onChange(of: scenePhase) {
            Task { await AppSync.refresh(context: modelContext) }
        }
        // Widget taps: scripturepal://stats and scripturepal://library.
        .onOpenURL { url in
            guard hasCompletedOnboarding else { return }
            switch url.host {
            case "library": selection = 1
            case "stats":   selection = 2
            default: break
            }
        }
        // Shown once on first launch; OnboardingView flips the same
        // AppStorage flag when finished, which dismisses this automatically.
        .fullScreenCover(isPresented: Binding(
            get: { !hasCompletedOnboarding },
            set: { isShowing in hasCompletedOnboarding = !isShowing }
        )) {
            OnboardingView()
                .environmentObject(themeManager)
        }
    }
}

extension ContentView {
    /// Runs once per launch. Records the version either way, so the card is
    /// shown at most once per release (see WhatsNew).
    fileprivate func checkWhatsNew() {
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let decision = WhatsNew.decide(current: current, lastSeen: lastSeenVersion, onboardingDone: hasCompletedOnboarding)
        guard decision != .nothing else { return }
        lastSeenVersion = current
        if decision == .show { showWhatsNew = true }
    }
}

/// A pending chapter reveal presented over the whole app.
private struct RevealItem: Identifiable {
    let id = UUID()
    let chapter: ChapterPointer
    let translation: String
}

#Preview {
    ContentView()
        .environmentObject(ThemeManager())
}
