//
//  Haptics.swift
//  ScripturePal
//
//  Centralizes the app's haptic feedback so the same action always feels the
//  same no matter which screen triggers it.
//

import UIKit

enum Haptics {

    /// Subtle tick for confirming a single chapter read was logged.
    static func chapterLogged() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }

    /// Success feedback for finishing a book cover to cover.
    static func bookCompleted() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    /// Distinct feedback for adding a book to Currently Reading.
    static func addedToCurrentlyReading() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    /// Light tick for choosing an option from a list (onboarding choices).
    static func selectionChanged() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}
