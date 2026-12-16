//
//  ReminderControls.swift
//  ScripturePal
//
//  The reminder toggle and time picker shared by Settings and the onboarding
//  reminders page. Both write the same @AppStorage keys (`remindersEnabled`,
//  `reminderTimes`), so the two screens always agree. Notification permission
//  is requested only when the user turns the toggle on.
//

import SwiftUI
import SwiftData
import UIKit

// MARK: - Toggle (with permission handling)

struct ReminderToggleRow: View {
    let theme: Theme
    var detail: String? = nil

    @AppStorage("remindersEnabled") private var enabled = false
    @AppStorage("reminderTimes") private var timesJSON = "[]"
    @ObservedObject private var manager = ReminderManager.shared
    @Environment(\.modelContext) private var modelContext

    /// Set when the user just tried to turn reminders on and was refused.
    @State private var wasRefused = false

    private var showDenied: Bool {
        manager.authorization == .denied && (enabled || wasRefused)
    }

    var body: some View {
        Group {
            Toggle(isOn: Binding(get: { enabled }, set: { setEnabled($0) })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Daily reminder")
                    if let detail {
                        Text(detail)
                            .font(.caption)
                            .foregroundColor(theme.textSecondary)
                    }
                }
            }
            .tint(theme.primary)

            if showDenied {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notifications are turned off for ScripturePal in iOS Settings.")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.primary)
                    .frame(minHeight: 44, alignment: .leading)
                }
            }
        }
        .task { await manager.refreshAuthorization() }
    }

    private func setEnabled(_ on: Bool) {
        guard on else {
            enabled = false
            wasRefused = false
            ReminderManager.shared.removeAll()
            return
        }
        Task {
            let granted = await ReminderManager.shared.requestAuthorization()
            wasRefused = !granted
            enabled = granted
            if granted {
                if ReminderPlanner.decode(timesJSON).isEmpty {
                    timesJSON = ReminderPlanner.encode([.defaultEvening])
                }
                await AppSync.refresh(context: modelContext)
            }
        }
    }
}

// MARK: - One time picker

struct ReminderTimePickerRow: View {
    @Binding var time: ReminderTime

    private var dateBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                time = ReminderTime(hour: parts.hour ?? time.hour, minute: parts.minute ?? time.minute)
            }
        )
    }

    var body: some View {
        DatePicker("Reminder time", selection: dateBinding, displayedComponents: .hourAndMinute)
    }
}
