//
//  ColumnTitle.swift
//  ScripturePal
//
//  Large page titles that line up with the content column on iPad.
//
//  The system draws a large navigation title at the screen's left edge, but on
//  iPad the page content sits in a centered column (max 640pt). In regular
//  width we therefore hide the system title and show the same large title as
//  the first row of the content (`ColumnTitleHeader`); on iPhone the system
//  large title is kept as is. The navigation title is still set, so back
//  buttons and accessibility keep working.
//

import SwiftUI

private struct ColumnTitleModifier: ViewModifier {
    let title: LocalizedStringKey
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                // An empty principal item hides the small centered title; the
                // page draws its own large one (ColumnTitleHeader).
                .toolbar { ToolbarItem(placement: .principal) { Text("") } }
        } else {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.large)
        }
    }
}

extension View {
    /// Sets the page's navigation title; large on iPhone, drawn in the content
    /// column on iPad. Pair with `ColumnTitleHeader` at the top of the content.
    func columnLargeTitle(_ title: LocalizedStringKey) -> some View {
        modifier(ColumnTitleModifier(title: title))
    }
}

/// The in-content large title, shown only in regular width. Place it as the
/// first row of the page's content column (inside the column's side padding).
struct ColumnTitleHeader: View {
    let title: LocalizedStringKey
    @Environment(\.horizontalSizeClass) private var sizeClass
    @EnvironmentObject private var themeManager: ThemeManager

    var body: some View {
        if sizeClass == .regular {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .foregroundColor(themeManager.current.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        }
    }
}
