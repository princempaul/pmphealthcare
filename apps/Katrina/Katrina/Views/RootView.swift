import SwiftUI

/// The app's sections, in the order they show. Tags are fixed: other code switches by number.
struct AppSection: Identifiable, Hashable {
    let id: Int
    let title: String
    let icon: String
    static let all = [
        AppSection(id: 0, title: "Tower", icon: "dot.radiowaves.left.and.right"),
        AppSection(id: 1, title: "Dispatch", icon: "sparkles"),
        AppSection(id: 2, title: "Missions", icon: "scope"),
        AppSection(id: 3, title: "Projects", icon: "square.grid.2x2"),
        AppSection(id: 5, title: "NP desk", icon: "stethoscope"),
        AppSection(id: 4, title: "Settings", icon: "gearshape"),
    ]
}

struct RootView: View {
    @EnvironmentObject var brain: BrainStore
    @EnvironmentObject var np: NPSession
    @Environment(\.scenePhase) private var phase
    @AppStorage("onboarded") private var onboarded = false
    @AppStorage("talk.open") private var talkOpen = false
    @AppStorage("nav.tab") private var tab = 0

    var body: some View {
        if !brain.hasFolder && !onboarded {
            OnboardingView(onboarded: $onboarded)
        } else {
            layout
            .onChange(of: phase) { _, p in np.scenePhaseChanged(p) }
            .onAppear { if UserDefaults.standard.object(forKey: "notify") as? Bool ?? true { Notifier.requestPermission() } }
            #if os(iOS)
            .fullScreenCover(isPresented: $talkOpen) { TalkView().environmentObject(ChatStore.shared) }
            #else
            .sheet(isPresented: $talkOpen) { TalkView().environmentObject(ChatStore.shared).frame(minWidth: 520, minHeight: 640) }
            #endif
        }
    }

    @ViewBuilder
    private func screen(_ id: Int) -> some View {
        switch id {
        case 1: DispatchView()
        case 2: MissionsView()
        case 3: ProjectsView()
        case 5: NPDeskView()
        case 4: SettingsView()
        default: TowerView(tab: $tab)
        }
    }

    @ViewBuilder
    private var layout: some View {
        #if os(macOS)
        // On the Mac: a sidebar on the left, the section on the right.
        NavigationSplitView {
            List(selection: Binding<Int?>(get: { tab }, set: { tab = $0 ?? 0 })) {
                ForEach(AppSection.all) { s in
                    Label(s.title, systemImage: s.icon).tag(s.id as Int?)
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 240)
        } detail: {
            screen(tab)
        }
        #else
        TabView(selection: $tab) {
            ForEach(AppSection.all) { s in
                screen(s.id).tabItem { Label(s.title, systemImage: s.icon) }.tag(s.id)
            }
        }
        #endif
    }
}
