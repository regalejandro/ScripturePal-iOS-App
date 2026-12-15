//
//  Confetti.swift
//  ScripturePal
//
//  A short confetti shower for finishing a book. Owned by ContentView and
//  drawn above everything (like the next-book popup), so any screen can
//  celebrate by calling `fire()` on the shared ConfettiTrigger.
//

import SwiftUI
import Combine
import UIKit

/// Shared switch for the confetti overlay.
@MainActor
final class ConfettiTrigger: ObservableObject {

    /// Identifies the burst currently on screen; nil when there isn't one.
    @Published fileprivate(set) var burstID: UUID?

    /// How long a screen should hold off its completion alert so the confetti
    /// gets a moment on its own. Zero when Reduce Motion skips the confetti.
    var alertDelay: TimeInterval {
        UIAccessibility.isReduceMotionEnabled ? 0 : 1.2
    }

    /// Starts a burst. Does nothing when Reduce Motion is on, so those users
    /// get the success haptic and the alert without the animation.
    func fire() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let id = UUID()
        burstID = id
        Task {
            try? await Task.sleep(for: .seconds(4))
            if burstID == id { burstID = nil }
        }
    }
}

/// Draws the current burst, if any. Never intercepts touches.
struct ConfettiOverlay: View {
    @ObservedObject var trigger: ConfettiTrigger
    let colors: [Color]

    var body: some View {
        ZStack {
            if let id = trigger.burstID {
                ConfettiBurst(colors: colors)
                    .id(id)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ConfettiBurst: View {

    private struct Piece {
        let x: CGFloat          // 0...1 across the width
        let delay: Double       // seconds before it starts falling
        let fall: CGFloat       // points per second
        let sway: CGFloat       // side-to-side distance
        let swayRate: Double
        let phase: Double
        let spin: Double        // radians per second
        let flutter: Double     // rate of the edge-on flip
        let size: CGSize
        let color: Color
    }

    private let pieces: [Piece]
    @State private var start = Date()

    init(colors: [Color]) {
        pieces = (0..<110).map { _ in
            Piece(
                x: .random(in: 0...1),
                delay: .random(in: 0...0.6),
                fall: .random(in: 260...460),
                sway: .random(in: 8...28),
                swayRate: .random(in: 2...4.5),
                phase: .random(in: 0...(2 * .pi)),
                spin: .random(in: -5...5),
                flutter: .random(in: 4...9),
                size: CGSize(width: .random(in: 6...10), height: .random(in: 9...15)),
                color: colors.randomElement() ?? .orange
            )
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                // Everything fades out together near the end.
                let fade = min(1, max(0, (3.4 - t) / 0.8))
                guard fade > 0 else { return }

                for piece in pieces {
                    let lt = t - piece.delay
                    guard lt > 0 else { continue }
                    let y = -20 + piece.fall * CGFloat(lt)
                    guard y < size.height + 20 else { continue }
                    let x = piece.x * size.width + CGFloat(sin(lt * piece.swayRate + piece.phase)) * piece.sway

                    var c = context
                    c.opacity = fade
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(piece.spin * lt + piece.phase))
                    c.scaleBy(x: 1, y: CGFloat(cos(lt * piece.flutter)))
                    c.fill(
                        Path(CGRect(x: -piece.size.width / 2, y: -piece.size.height / 2,
                                    width: piece.size.width, height: piece.size.height)),
                        with: .color(piece.color)
                    )
                }
            }
        }
    }
}
