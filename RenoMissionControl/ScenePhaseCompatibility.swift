import SwiftUI

#if os(iOS)
extension View {
    @ViewBuilder
    func onScenePhaseChange(_ phase: ScenePhase, perform action: @escaping (ScenePhase) -> Void) -> some View {
        if #available(iOS 17.0, *) {
            onChange(of: phase) { _, newPhase in action(newPhase) }
        } else {
            legacyScenePhaseChange(phase, perform: action)
        }
    }

    @available(iOS, deprecated: 17.0)
    private func legacyScenePhaseChange(_ phase: ScenePhase, perform action: @escaping (ScenePhase) -> Void) -> some View {
        onChange(of: phase, perform: action)
    }
}
#endif
