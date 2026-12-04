import FirebaseCore
import SwiftUI

@main
struct AdibasaApp: App {
    @State private var appState: AppState

    init() {
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        _appState = State(initialValue: AppState())
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(appState)
        }
    }
}
