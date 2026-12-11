import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.scenePhase) private var scenePhase
    @State private var showOnboarding = false

    var body: some View {
        TabView {
            MapScreen(env: env)
                .tabItem { Label("Courts", systemImage: "map.fill") }
            PlayView()
                .tabItem { Label("Play", systemImage: "figure.pickleball") }
                .badge(env.games.pendingConfirmations.count)
            FriendsView()
                .tabItem { Label("Friends", systemImage: "person.2.fill") }
                .badge(env.games.friendsList.incoming.count + env.games.unreadMessages)
        }
            .onAppear { showOnboarding = !env.preferences.hasCompletedOnboarding && !env.config.isUITesting }
            .fullScreenCover(isPresented: $showOnboarding) { OnboardingView { showOnboarding = false } }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .active:
                    env.location.startUpdates()
                    env.presence.appBecameActive()
                    Task {
                        await env.contributor.refresh()
                        await env.account.refresh()
                        if env.account.hasAccount { await env.games.refresh() }   // unread messages, requests, confirmations
                    }
                case .background:
                    env.presence.appMovedToBackground()
                    // Foreground-only location: stop as soon as the app leaves the screen.
                    env.location.stopUpdates()
                default:
                    break
                }
            }
    }
}
