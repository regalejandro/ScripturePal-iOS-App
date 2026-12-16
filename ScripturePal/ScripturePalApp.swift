//
//  ScripturePalApp.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 11/17/25.
//

import SwiftUI
import SwiftData
import UIKit

@main
struct ScripturePalApp: App {
    @StateObject private var themeManager = ThemeManager()
    
    @AppStorage("themePreference")
    private var themePreference: ThemePreference = .system

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(themeManager)
                // Appearance setting: System follows the device, or force Light/Dark.
                // Applied to the window (not with preferredColorScheme) so sheets,
                // menus and popovers, which are presented separately, follow it too.
                .onAppear { if themePreference != .system { applyInterfaceStyle() } }
                .onChange(of: themePreference) { applyInterfaceStyle() }
        }
        .modelContainer(for: [ReadingRecord.self, CustomGroup.self, CurrentlyReading.self, BookCompletion.self])
    }

    private func applyInterfaceStyle() {
        let style = themePreference.interfaceStyle
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = style
            }
        }
    }
}


