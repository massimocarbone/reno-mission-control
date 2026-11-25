#if os(iOS)
import SwiftUI
import UIKit

@MainActor
struct ReminderSettingsView: View {
    @ObservedObject var reminders: HourlyReminders
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Form {
            Section {
                timePicker("First reminder", selection: $reminders.firstMinute)
                timePicker("Stop after", selection: $reminders.lastMinute)
            } footer: {
                Text("Reminders start at the first time and repeat hourly until the cutoff. Set both times the same for one reminder per day. An earlier cutoff continues past midnight.")
            }

            Section {
                Toggle("Prompt for a response", isOn: $reminders.prominent)
                if reminders.prominent {
                    Text("Hold the notification for check-in, snooze, and skip. For a banner that stays visible, choose Persistent in iPhone notification settings.")
                        .font(.footnote)
                }
                if reminders.notificationsBlocked {
                    Text("Notifications are off in iPhone Settings.")
                    Button("Open Notification Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                            openURL(url)
                        }
                    }
                } else {
                    Button(reminders.hasSchedule ? "Update Schedule" : "Turn On Reminders") {
                        Task { await reminders.saveSchedule() }
                    }
                }

                if reminders.hasSchedule {
                    Button("Turn Off Reminders", role: .destructive) {
                        Task { await reminders.turnOff() }
                    }
                }
            } footer: {
                if !reminders.notificationsBlocked, let next = reminders.nextReminder {
                    Text("Next reminder \(next.formatted(date: .abbreviated, time: .shortened))")
                }
            }
        }
        .disabled(reminders.isUpdating)
        .navigationTitle("Hourly Reminders")
        .task { await reminders.refresh() }
        .onScenePhaseChange(scenePhase) { phase in
            if phase == .active {
                Task { await reminders.refresh() }
            }
        }
        .alert("Couldn’t update reminders", isPresented: $reminders.showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Try saving the schedule again.")
        }
    }

    private func timePicker(_ title: String, selection: Binding<Int>) -> some View {
        let time = Binding(
            get: { Date(timeIntervalSinceReferenceDate: TimeInterval(selection.wrappedValue * 60)) },
            set: { date in
                let parts = Calendar.current.dateComponents(in: .gmt, from: date)
                if let hour = parts.hour, let minute = parts.minute {
                    selection.wrappedValue = hour * 60 + minute
                }
            }
        )
        return DatePicker(title, selection: time, displayedComponents: .hourAndMinute)
            .environment(\.timeZone, .gmt)
    }
}
#endif
