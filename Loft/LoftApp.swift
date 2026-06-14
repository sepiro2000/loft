import SwiftUI

@main
struct LoftApp: App {
    var body: some Scene {
        WindowGroup("Loft") {
            ContentView()
                .preferredColorScheme(.light)
        }
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1140, height: 780)
        .windowStyle(.hiddenTitleBar)
    }
}
