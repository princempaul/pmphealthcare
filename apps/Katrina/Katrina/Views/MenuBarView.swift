#if os(macOS)
import AppKit
import SwiftUI

/// The menu under the menu bar icon on the Mac: what needs Paul, the newest briefs, and a way in.
struct MenuBarView: View {
    @EnvironmentObject var brain: BrainStore
    @EnvironmentObject var github: GitHubStore
    @EnvironmentObject var sites: SiteMonitor
    @EnvironmentObject var briefs: BriefStore
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openURL) private var openURL
    @AppStorage("nav.tab") private var tab = 0

    var body: some View {
        let needs = TowerBoard.needsYou(brain: brain, github: github, sites: sites).filter { $0.level != .info }
        if needs.isEmpty {
            Text("All clear. Nothing needs you.")
        } else {
            Text("Needs you")
            ForEach(needs.prefix(8)) { item in
                Button((item.level == .action ? "● " : "○ ") + item.title) { show(0) }
            }
        }
        Divider()
        ForEach(BriefStore.Page.Kind.core, id: \.self) { kind in
            if let p = briefs.newest(kind), let url = p.url {
                Button("\(p.title) in Notion") { openURL(url) }
            }
        }
        Button("Dispatch") { show(1) }
        Button("Open Katrina PA") { show(tab) }
        Divider()
        Button("Quit") { NSApplication.shared.terminate(nil) }
    }

    private func show(_ section: Int) {
        tab = section
        NSApp.activate(ignoringOtherApps: true)
        if let w = NSApp.windows.first(where: { $0.canBecomeMain }) { w.makeKeyAndOrderFront(nil) } else { openWindow(id: "main") }
    }
}
#endif
