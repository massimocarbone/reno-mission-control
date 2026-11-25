import SwiftUI

@main
@MainActor
struct RenoMissionControlApp: App {
    @StateObject private var store = CheckInStore()

    var body: some Scene {
        WindowGroup {
            CheckInView(store: store)
                .tint(.indigo)
        }
    }
}
