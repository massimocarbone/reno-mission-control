import SwiftUI
import UserNotifications

@main
@MainActor
struct RenoMissionControlApp: App {
    @UIApplicationDelegateAdaptor(ReminderActions.self) private var actions
    @StateObject private var store = CheckInStore()

    var body: some Scene {
        WindowGroup {
            CheckInView(store: store)
                .environmentObject(actions)
                .tint(.indigo)
                .alert("Time for a check-in", isPresented: Binding(get: { actions.showPrompt }, set: { actions.showPrompt = $0 })) {
                    Button("Check In") { actions.openCheckIn() }
                    Button("Snooze 10 Minutes") { Task { await actions.snooze() } }
                    Button("Skip", role: .cancel) {}
                }
                .alert("Couldn’t schedule snooze", isPresented: Binding(get: { actions.snoozeFailed }, set: { actions.snoozeFailed = $0 })) {
                    Button("OK") {}
                }
        }
    }
}

final class ReminderActions: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    static let category = "RENO_RESPONSE"
    static let snoozedID = "reno-snoozed-check-in"
    @Published var showPrompt = false
    @Published var snoozeFailed = false
    @Published private(set) var navigationID = UUID()

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let actions = [
            UNNotificationAction(identifier: "checkIn", title: "Check In", options: .foreground),
            UNNotificationAction(identifier: "snooze", title: "Snooze 10 Minutes"),
            UNNotificationAction(identifier: "skip", title: "Skip")
        ]
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: actions, intentIdentifiers: [])])
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        guard notification.request.content.categoryIdentifier == Self.category else { return [] }
        await MainActor.run { showPrompt = true }
        return [.sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        switch response.actionIdentifier {
        case "snooze": await snooze()
        case "checkIn", UNNotificationDefaultActionIdentifier: await MainActor.run { openCheckIn() }
        default: break
        }
    }

    @MainActor func openCheckIn() {
        navigationID = UUID()
    }

    func snooze() async {
        let content = UNMutableNotificationContent()
        content.title = "Time for your snoozed check-in"
        content.body = "Check in now, snooze for 10 minutes, or skip."
        content.sound = .default
        content.categoryIdentifier = Self.category
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 600, repeats: false)
        do {
            try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.snoozedID, content: content, trigger: trigger))
        } catch {
            await MainActor.run { snoozeFailed = true }
        }
    }
}
