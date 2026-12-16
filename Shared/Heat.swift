//
//  Heat.swift
//  ScripturePal
//
//  Read-level color scale, shared by the app's grids and the widgets.
//

import SwiftUI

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
