import SwiftUI
import UIKit

@main
struct PlacesApp: App {
    @State private var model = AppModel(config: .current)
    @Environment(\.scenePhase) private var scenePhase

    init() {
        if LaunchConfig.current.disableAnimations {
            UIView.setAnimationsEnabled(false)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onChange(of: scenePhase, initial: true) { _, phase in
                    model.scenePhaseChanged(to: phase)
                }
        }
    }
}
