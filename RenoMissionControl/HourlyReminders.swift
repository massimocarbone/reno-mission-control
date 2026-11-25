import Combine
import Foundation
import UserNotifications

struct ReminderWindow {
    static let minutesPerDay = 24 * 60

    let firstMinute: Int
    let lastMinute: Int

    var minutes: [Int] {
        let day = Self.minutesPerDay
        let duration = (lastMinute - firstMinute + day) % day
        return stride(from: 0, through: duration, by: 60).map { (firstMinute + $0) % day }
    }
}

@MainActor
final class HourlyReminders: ObservableObject {
    @Published var prominent = UserDefaults.standard.bool(forKey: "prominentReminders")
    @Published var firstMinute: Int
    @Published var lastMinute: Int
    @Published private(set) var hasSchedule = false
    @Published private(set) var nextReminder: Date?
    @Published private(set) var notificationsBlocked = false
    @Published private(set) var isUpdating = false
    @Published var showError = false

    private let preferencesKey = "hourlyReminderWindowMinutes"
    private static let reminderPrefix = "reno-hourly-reminder-"

    init() {
        let saved = UserDefaults.standard.array(forKey: preferencesKey) as? [Int]
        let previousHours = UserDefaults.standard.array(forKey: "hourlyReminderWindow") as? [Int]
        let minutes = saved ?? previousHours?.filter { (0..<24).contains($0) }.map { $0 * 60 }
        let validMinutes = 0..<ReminderWindow.minutesPerDay
        firstMinute = minutes?.first.flatMap { validMinutes.contains($0) ? $0 : nil } ?? 9 * 60
        lastMinute = minutes?.last.flatMap { validMinutes.contains($0) ? $0 : nil } ?? 21 * 60
    }

    func refresh() async {
        guard !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        notificationsBlocked = settings.authorizationStatus == .denied
        await readSchedule(from: center)
    }

    func saveSchedule() async {
        guard !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }

        let window = ReminderWindow(firstMinute: firstMinute, lastMinute: lastMinute)
        let center = UNUserNotificationCenter.current()

        do {
            let settings = await center.notificationSettings()
            if settings.authorizationStatus == .notDetermined {
                let authorized = try await center.requestAuthorization(options: [.alert, .sound])
                notificationsBlocked = !authorized
            } else {
                notificationsBlocked = settings.authorizationStatus == .denied
            }
            guard !notificationsBlocked else { return }

            try await replaceSchedule(with: window, in: center)
            UserDefaults.standard.set(prominent, forKey: "prominentReminders")
            UserDefaults.standard.set([window.firstMinute, window.lastMinute], forKey: preferencesKey)
        } catch {
            showError = true
        }
        await readSchedule(from: center)
    }

    func turnOff() async {
        guard !isUpdating else { return }
        isUpdating = true
        defer { isUpdating = false }

        let center = UNUserNotificationCenter.current()
        let identifiers = await reminderRequests(in: center).map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: identifiers + [ReminderActions.snoozedID])
        hasSchedule = false
        nextReminder = nil
    }

    private func replaceSchedule(with window: ReminderWindow, in center: UNUserNotificationCenter) async throws {
        let existing = Set(await reminderRequests(in: center).map(\.identifier))
        let minutes = window.minutes
        let suffix = prominent ? "-prompt" : ""
        let desired = Set(minutes.map { Self.identifier(for: $0) + suffix })
        let additions = desired.subtracting(existing)

        let content = UNMutableNotificationContent()
        content.title = "Time for a Reno check-in"
        content.body = "Take a moment to log how you’re feeling."
        content.sound = .default
        if prominent {
            content.categoryIdentifier = ReminderActions.category
            content.body = "Check in now, snooze for 10 minutes, or skip this reminder."
        }

        do {
            for minute in minutes {
                let identifier = Self.identifier(for: minute) + suffix
                guard additions.contains(identifier) else { continue }
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: DateComponents(hour: minute / 60, minute: minute % 60),
                    repeats: true
                )
                try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
            }
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: Array(additions))
            throw error
        }

        var obsolete = Array(existing.subtracting(desired))
        if !prominent { obsolete.append(ReminderActions.snoozedID) }
        center.removePendingNotificationRequests(withIdentifiers: obsolete)
    }

    private func readSchedule(from center: UNUserNotificationCenter) async {
        let requests = await reminderRequests(in: center)
        hasSchedule = !requests.isEmpty
        nextReminder = requests.compactMap {
            ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
        }.min()
    }

    private func reminderRequests(in center: UNUserNotificationCenter) async -> [UNNotificationRequest] {
        await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(Self.reminderPrefix) }
    }

    private static func identifier(for minute: Int) -> String {
        // Retain the original identifiers for on-the-hour reminders.
        let hour = minute / 60
        let remainder = minute % 60
        let base = "\(reminderPrefix)\(hour)"
        return remainder == 0 ? base : "\(base)-\(remainder)"
    }
}
