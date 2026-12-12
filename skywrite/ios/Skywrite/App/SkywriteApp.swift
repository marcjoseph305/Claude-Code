import SwiftUI

@main
struct SkywriteApp: App {
  @StateObject private var session = SessionStore()
  @StateObject private var groups = GroupStore()
  @StateObject private var messages = MessageStore()
  @StateObject private var location = LocationService()
  @StateObject private var geo = GeospatialController()
  @State private var pendingInvite: String?

  var body: some Scene {
    WindowGroup {
      RootView(pendingInvite: $pendingInvite)
        .environmentObject(session)
        .environmentObject(groups)
        .environmentObject(messages)
        .environmentObject(location)
        .environmentObject(geo)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .task { await session.observeAuth() }
        .onOpenURL { url in
          if let code = InviteLink.code(from: url) { pendingInvite = code }
        }
    }
  }
}

struct RootView: View {
  @EnvironmentObject private var session: SessionStore
  @EnvironmentObject private var groups: GroupStore
  @Binding var pendingInvite: String?

  var body: some View {
    ZStack {
      Theme.bg.ignoresSafeArea()
      switch session.state {
      case .loading:
        ProgressView()
      case .signedOut:
        SignInView()
      case .signedIn:
        MainTabView()
          .task(id: pendingInvite) {
            // Invite links opened before or after sign-in are applied once signed in.
            guard let code = pendingInvite else { return }
            pendingInvite = nil
            await groups.join(code: code)
          }
      }
    }
  }
}
