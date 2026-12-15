//
//  Metrics.swift
//  ScripturePal
//
//  Shared layout constants, so cards look the same on every screen.
//

import CoreGraphics

enum Metrics {
    /// Corner radius for every card-style container (tiles, stat cards, log
    /// cards). Smaller controls (chapter squares, swatches) and the modal
    /// popup keep their own radii on purpose, to read as a different level.
    static let cardRadius: CGFloat = 16
}
