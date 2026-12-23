import SwiftUI

@main
struct LetsWalkApp: App {
    @State private var model = WalkModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.dark)
                .onChange(of: phase) { _, now in if now == .active { model.returnedToForeground() } }
        }
    }
}
