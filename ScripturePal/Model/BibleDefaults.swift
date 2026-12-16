//
//  BibleDefaults.swift
//  ScripturePal
//
//  The translation and tradition a brand-new install starts on, chosen from
//  the device language. Only ever used as the initial value of the
//  `selectedTranslation` / `selectedTradition` AppStorage keys, so anything a
//  user (or an earlier version) has already stored always wins.
//

import Foundation

enum BibleDefaults {

    /// Spanish-language devices start on the Biblia de Jerusalén (the Catholic
    /// default, mirroring Douay-Rheims/Knox for English); everyone else keeps
    /// the long-standing English default.
    static func translation(locale: Locale = .current) -> String {
        isSpanish(locale) ? "Biblia de Jerusalén" : "Douay-Rheims/Knox"
    }

    static func tradition(locale: Locale = .current) -> String {
        "Catholic"
    }

    private static func isSpanish(_ locale: Locale) -> Bool {
        locale.language.languageCode?.identifier == "es"
    }
}
