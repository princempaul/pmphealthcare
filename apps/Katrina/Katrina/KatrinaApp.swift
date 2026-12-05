import SwiftUI
#if os(macOS)
import AppKit
#endif
#if os(iOS)
import BackgroundTasks
#endif

@main
struct KatrinaApp: App {
    @StateObject private var brain = BrainStore.shared
    @StateObject private var chat = ChatStore.shared
    @StateObject private var github = GitHubStore.shared
    @StateObject private var sites = SiteMonitor.shared
    @StateObject private var np = NPSession.shared
    @StateObject private var briefs = BriefStore.shared
    @StateObject private var calendar = CalendarStore.shared
    @StateObject private var deadlines = DeadlineStore.shared
    @AppStorage("nav.tab") private var tab = 0
    @AppStorage("appearance") private var appearance = 2   // 0 system, 1 light, 2 dark (the tower default)
    @Environment(\.scenePhase) private var phase

    static let refreshTask = "ca.pmphealthcare.katrina.refresh"

    init() {
        NotificationRouter.register()
        #if os(macOS)
        Self.keepMenuBarFresh()
        #endif
    }

    #if os(macOS)
    /// On the Mac the menu bar item outlives the window. While no window is open, refresh every two minutes
    /// so the count in the menu bar and the notifications stay true.
    private static func keepMenuBarFresh() {
        Task { @MainActor in
            var tick = 0
            while true {
                try? await Task.sleep(for: .seconds(120))
                let windowOpen = NSApplication.shared.windows.contains { $0.isVisible && $0.canBecomeMain }
                // The window's own loop only runs while the app is in front.
                if windowOpen && NSApplication.shared.isActive { continue }
                let brain = BrainStore.shared, github = GitHubStore.shared, sites = SiteMonitor.shared
                await Dispatcher.refresh(brain: brain, github: github)
                await sites.refresh()
                CalendarStore.shared.reload()
                if tick % 10 == 0 { await BriefStore.shared.refresh() }
                Notifier.update(with: TowerBoard.needsYou(brain: brain, github: github, sites: sites))
                tick += 1
            }
        }
    }
    #endif

    var body: some Scene {
        WindowGroup(id: "main") {
            RootView()
                .environmentObject(brain)
                .environmentObject(chat)
                .environmentObject(github)
                .environmentObject(sites)
                .environmentObject(np)
                .environmentObject(briefs)
                .environmentObject(calendar)
                .environmentObject(deadlines)
                .tint(Theme.accent)
                .preferredColorScheme(appearance == 1 ? .light : appearance == 2 ? .dark : nil)
                .task(id: phase) { await liveLoop() }
        }
        #if os(iOS)
        .onChange(of: phase) { _, p in if p == .background { Self.scheduleBackground() } }
        .backgroundTask(.appRefresh(Self.refreshTask)) { await backgroundRefresh() }
        #endif
        #if os(macOS)
        .defaultSize(width: 1180, height: 820)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Refresh") { Task { await refreshAll() } }.keyboardShortcut("r")
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { tab = 4 }.keyboardShortcut(",")
            }
            CommandMenu("Go") {
                ForEach(Array(AppSection.all.enumerated()), id: \.element.id) { n, s in
                    Button(s.title) { tab = s.id }.keyboardShortcut(KeyEquivalent(Character("\(n + 1)")))
                }
            }
        }
        #endif
        #if os(macOS)
        // A small tower in the menu bar: how many things need Paul, without opening the window.
        MenuBarExtra {
            MenuBarView().environmentObject(brain).environmentObject(github).environmentObject(sites).environmentObject(briefs)
        } label: {
            let n = TowerBoard.needsYou(brain: brain, github: github, sites: sites).filter { $0.level == .action }.count
            Image(systemName: n > 0 ? "exclamationmark.circle.fill" : "dot.radiowaves.left.and.right")
            if n > 0 { Text("\(n)") }
        }
        #endif
    }

    /// While the app is open: Mac files every 15 s, GitHub every minute, websites every 2 minutes, briefs every 20.
    @MainActor
    private func liveLoop() async {
        guard phase == .active else { return }
        var tick = 0
        while !Task.isCancelled {
            await brain.reload()
            if github.hasToken { if tick % 4 == 0 { await github.refresh(slugs: slugs) } }
            else { Dispatcher.adoptGitHub(brain: brain, github: github) }
            if tick % 8 == 0 { await sites.refresh() }
            if tick % 20 == 0 { calendar.reload() }
            if tick % 80 == 0 { await briefs.refresh() }   // every 20 minutes
            Notifier.update(with: TowerBoard.needsYou(brain: brain, github: github, sites: sites))
            tick += 1
            try? await Task.sleep(for: .seconds(15))
        }
    }

    @MainActor
    private var slugs: [String] { brain.projects.compactMap { GitHubStore.slug(fromRemote: $0.project.remote) } }

    @MainActor
    private func refreshAll() async {
        await Dispatcher.refresh(brain: brain, github: github)
        await sites.refresh()
    }

    #if os(iOS)
    static func scheduleBackground() {
        let req = BGAppRefreshTaskRequest(identifier: refreshTask)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    /// iOS wakes the app now and then: check everything and notify if something new needs Paul.
    private func backgroundRefresh() async {
        Self.scheduleBackground()
        await refreshAll()
        await briefs.refresh()
        await MainActor.run { Notifier.update(with: TowerBoard.needsYou(brain: brain, github: github, sites: sites)) }
    }
    #endif
}
