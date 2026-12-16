//
//  ChapterRevealView.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 3/4/26.
//

import SwiftUI

struct ChapterRevealView: View {
    
    let chapter: ChapterPointer
    let translation: String
    let onDismiss: () -> Void

    @EnvironmentObject var themeManager: ThemeManager

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var stage: Int = 0
    @State private var showContent = false
    /// Set when the user taps to skip, so the scheduled steps that haven't
    /// fired yet don't wind the stage backwards.
    @State private var skipped = false

    /// Scales with Dynamic Type so a large text size doesn't clip the number.
    @ScaledMetric(relativeTo: .largeTitle) private var chapterNumberSize: CGFloat = 64
    
    var body: some View {
        ZStack {
            themeManager.current.background
                .ignoresSafeArea()
            
            // Tapping anywhere jumps straight to the finished state.
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture { skipToEnd() }
                .accessibilityHidden(true)
            
            VStack(spacing: 24) {

                
                if stage >= 1 {
                    Text(chapter.bookName)
                        .font(.largeTitle.weight(.semibold))
                        .foregroundColor(themeManager.current.textPrimary)
                        .opacity(stage >= 1 ? 1 : 0)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                
                if stage >= 2 {
                    Text("Chapter \(chapter.chapter)")
                        .font(.system(size: chapterNumberSize, weight: .bold))
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .foregroundColor(themeManager.current.primary)
                        .scaleEffect(stage >= 2 ? 1 : 0.6)
                        .opacity(stage >= 2 ? 1 : 0)
                        .animation(.spring(response: 0.6, dampingFraction: 0.7), value: stage)
                }
                
                if stage >= 3 {
                    Text(translation)
                        .font(.caption)
                        .foregroundColor(themeManager.current.textSecondary)
                        .transition(.opacity)
                }
                
                if stage >= 4 {
                    Button {
                        onDismiss()
                    } label: {
                        Text("Begin Reading")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                    }
                    .glassProminentOrFallback(tint: themeManager.current.primary)
                    // Same width as the app's content cards (640pt column minus
                    // its 16pt margins), so on iPad the button doesn't span the
                    // screen. The 40pt side padding still applies on iPhone.
                    .frame(maxWidth: 608)
                    .padding(.top, 30)
                    .padding(.horizontal, 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                
            }
            .padding()
        }
        .onAppear {
            runRevealSequence()
        }
    }
    
    /// Jumps to the final state (button visible) for anyone who doesn't want
    /// to wait through the animation.
    private func skipToEnd() {
        guard stage < 4 else { return }
        skipped = true
        withAnimation(.easeInOut(duration: 0.2)) { stage = 4 }
    }

    private func runRevealSequence() {

        // Reduce Motion: no staged animation, show everything at once.
        if reduceMotion {
            skipped = true
            stage = 4
            return
        }

        let light = UIImpactFeedbackGenerator(style: .light)
        let medium = UIImpactFeedbackGenerator(style: .medium)
        let heavy = UIImpactFeedbackGenerator(style: .heavy)
        
        light.prepare()
        medium.prepare()
        heavy.prepare()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            guard !skipped else { return }
            withAnimation(.easeInOut(duration: 0.5)) {
                stage = 1
            }
            light.impactOccurred()
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard !skipped else { return }
            withAnimation {
                stage = 2
            }
            medium.impactOccurred()
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            guard !skipped else { return }
            withAnimation {
                stage = 3
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard !skipped else { return }
            withAnimation {
                stage = 4
            }
            heavy.impactOccurred()
        }
    }
}

/*#Preview {
    ChapterRevealView()
}*/
