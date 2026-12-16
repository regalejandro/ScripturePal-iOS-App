//
//  DisplayNames.swift
//  ScripturePal
//
//  Displayed names for values the app stores and matches as English strings:
//  traditions ("Catholic") and built-in group names ("Gospels"). The stored
//  value never changes (it's an identifier in AppStorage, SwiftData and
//  booknames.json); only what the user reads is looked up in the string
//  catalog, with the English id as the catalog key.
//
//  Only built-in names go through here. Names the user typed for their own
//  custom groups are shown exactly as entered.
//

import Foundation

/// `nonisolated`: pure string lookup, so it can be passed as a plain function
/// (e.g. `map(DisplayName.group)`) from any context.
nonisolated enum DisplayName {

    /// "Catholic" / "Orthodox" / "Protestant", in the app language.
    static func tradition(_ id: String) -> String {
        String(localized: String.LocalizationValue(id))
    }

    /// A built-in group such as "Torah" or "Pauline Epistles", in the app language.
    static func group(_ id: String) -> String {
        String(localized: String.LocalizationValue(id))
    }
}
