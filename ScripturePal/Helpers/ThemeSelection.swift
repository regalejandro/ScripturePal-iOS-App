//
//  ThemeSelection.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 1/14/26.
//

import Foundation
import SwiftUI
import Combine
import UIKit

final class ThemeManager: ObservableObject {

    @AppStorage("selectedTheme") private var selectedThemeRaw: String = AppTheme.parchment.rawValue

    @Published private(set) var current: Theme

    init() {
        let raw =
            UserDefaults.standard.string(forKey: "selectedTheme")
            ?? AppTheme.parchment.rawValue

        let baseTheme = AppTheme(rawValue: raw) ?? .parchment
        let isDark = UITraitCollection.current.userInterfaceStyle == .dark
        self.current = isDark ? baseTheme.dark.theme : baseTheme.light.theme
    }

    // Apply the correct variant based on system appearance
    func apply(systemScheme: ColorScheme) {
        let baseTheme =
            AppTheme(rawValue: selectedThemeRaw) ?? .parchment

        let variant =
            systemScheme == .dark
                ? baseTheme.dark
                : baseTheme.light

        current = variant.theme
    }

    // Called when the user picks a different theme
    func setBaseTheme(
        _ theme: AppTheme,
        systemScheme: ColorScheme
    ) {
        selectedThemeRaw = theme.rawValue
        apply(systemScheme: systemScheme)
    }
}
