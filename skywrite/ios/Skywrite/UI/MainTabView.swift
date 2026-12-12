import SwiftUI

enum AppTab: Hashable { case sky, nearby, groups }

struct MainTabView: View {
  @EnvironmentObject private var groups: GroupStore
  @State private var tab: AppTab = .sky
  /// Set from Nearby's "Look": the Sky screen shows a turn-to arrow toward it.
  @State private var lookTarget: SkyMessage?

  var body: some View {
    TabView(selection: $tab) {
      SkyView(lookTarget: $lookTarget, goToGroups: { tab = .groups })
        .tabItem { Label("Sky", systemImage: "building.2") }
        .tag(AppTab.sky)
      NearbyView(onLook: { message in
        lookTarget = message
        tab = .sky
      })
      .tabItem { Label("Nearby", systemImage: "location.north.circle") }
      .tag(AppTab.nearby)
      GroupsView()
        .tabItem { Label("Groups", systemImage: "person.2") }
        .tag(AppTab.groups)
    }
    .toolbarBackground(Theme.bg.opacity(0.94), for: .tabBar)
    .toolbarBackground(.visible, for: .tabBar)
    .task { await groups.load() }
    .toast($groups.notice)
  }
}
