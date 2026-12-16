//
//  ScripturePalWidgetsBundle.swift
//  ScripturePalWidgets
//
//  Entry point for the ScripturePal widgets. All three only read the small
//  snapshot the app writes (see WidgetSnapshot) and derive what to show from
//  the clock.
//

import WidgetKit
import SwiftUI

@main
struct ScripturePalWidgetsBundle: WidgetBundle {
    var body: some Widget {
        StreakWidget()
        StreakGridWidget()
        CurrentlyReadingWidget()
    }
}
