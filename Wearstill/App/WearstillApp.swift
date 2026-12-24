import SwiftUI

@main
struct WearstillApp: App {
    @State private var studio = Studio()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(studio)
                .tint(Brand.accent)
                .task { await studio.start() }
        }
    }
}
