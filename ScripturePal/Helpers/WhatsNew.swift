//
//  WhatsNew.swift
//  ScripturePal
//
//  Decides whether to show the "What's new" card after an update. Pure
//  Foundation so the standalone check (Scripts/run_widget_check.sh) can run it.
//
//  Why this shape: the app never stored a "last seen version" before, so an
//  existing user updating has onboarding done but nothing stored, while a new
//  install has onboarding not done. That is the only signal that tells them
//  apart. Releases are compared by major.minor, so a patch update of a release
//  the user already saw (1.2.0 → 1.2.1) stays quiet.
//

import Foundation

enum WhatsNew {

    enum Decision: Equatable {
        /// Show the card, then record the version.
        case show
        /// Show nothing, but record the version (new install, or a release without a card).
        case recordOnly
        /// Already handled.
        case nothing
    }

    /// Releases that have a card. Add a new entry (and its copy in
    /// `WhatsNewView`) when a release deserves one; releases without one are
    /// recorded silently.
    private static let releasesWithCard: Set<String> = ["1.2"]

    /// "1.2.0" → "1.2". Nil when the string isn't a version (e.g. the "—"
    /// placeholder when the bundle has no version).
    static func release(of version: String) -> String? {
        let parts = version.split(separator: ".")
        guard parts.count >= 2, parts.prefix(2).allSatisfy({ Int($0) != nil }) else { return nil }
        return "\(parts[0]).\(parts[1])"
    }

    static func hasCard(forVersion version: String) -> Bool {
        release(of: version).map(releasesWithCard.contains) ?? false
    }

    static func decide(current: String, lastSeen: String, onboardingDone: Bool) -> Decision {
        guard onboardingDone else { return .recordOnly }
        guard let currentRelease = release(of: current) else { return .recordOnly }
        if release(of: lastSeen) == currentRelease { return .nothing }
        return hasCard(forVersion: current) ? .show : .recordOnly
    }
}
