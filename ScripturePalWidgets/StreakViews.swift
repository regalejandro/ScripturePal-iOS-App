//
//  StreakViews.swift
//  ScripturePalWidgets
//
//  Pieces shared by the two streak widgets. The flame carries the state, the
//  same way it does in the app's StreakCard: filled = secured today, outlined
//  in the warning color = alive but not read yet today.
//

import SwiftUI
import WidgetKit

struct StreakBlock: View {
    let streak: StreakState
    let theme: Theme

    private var days: Int {
        switch streak {
        case .secured(let d), .atRisk(let d): return d
        case .none: return 0
        }
    }

    private var isAtRisk: Bool { if case .atRisk = streak { return true } else { return false } }
    private var hasStreak: Bool { if case .none = streak { return false } else { return true } }

    private var flameColor: Color {
        if isAtRisk { return theme.warning }
        return hasStreak ? theme.accent : theme.textSecondary.opacity(0.6)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: hasStreak && !isAtRisk ? "flame.fill" : "flame")
                .font(.title2.weight(.semibold))
                .foregroundColor(flameColor)
                .widgetAccentable()
                .accessibilityHidden(true)

            Spacer(minLength: 0)

            if hasStreak {
                Text("\(days)")
                    .font(.system(size: 40, weight: .bold, design: .serif))
                    .foregroundColor(theme.textPrimary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(days == 1 ? String(localized: "day streak") : String(localized: "days streak"))
                    .font(.footnote.weight(.medium))
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if isAtRisk {
                    Text("Read today to keep it")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(theme.warning)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .padding(.top, 2)
                }
            } else {
                Text("Start a streak")
                    .font(.system(.headline, design: .serif).weight(.bold))
                    .foregroundColor(theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text("Read a chapter today")
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

extension StreakState {
    /// One spoken sentence for VoiceOver.
    var spokenSummary: String {
        switch self {
        case .secured(let d): return String(localized: "\(d) day streak, read today")
        case .atRisk(let d):  return String(localized: "\(d) day streak, not read yet today")
        case .none:           return String(localized: "No streak. Read a chapter today to start one.")
        }
    }
}
