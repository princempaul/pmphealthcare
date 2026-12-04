import SwiftUI

struct BriefsRoute: Hashable {}

/// The operator brief and the nightly review from Notion, newest first.
struct BriefsView: View {
    @EnvironmentObject var briefs: BriefStore
    @Binding var tab: Int
    @Binding var path: NavigationPath

    var body: some View {
        List {
            if !briefs.hasToken {
                Section {
                    Text("Add a Notion token in Settings and your morning brief and nightly review show up here.")
                    Button("Open Settings") { path = NavigationPath(); tab = 4 }
                }
            } else {
                if let e = briefs.error {
                    Section { Text(e).font(.footnote).foregroundStyle(Theme.watch) }
                }
                if let read = briefs.lastRead, Date().timeIntervalSince(read) > 3600 {
                    Section { Label("Saved copy from \(read.formatted(date: .abbreviated, time: .shortened)). Pull down to refresh.", systemImage: "icloud.slash").font(.footnote).foregroundStyle(.secondary) }
                }
                Section("Latest") {
                    ForEach(BriefStore.Page.Kind.core, id: \.self) { kind in
                        if let p = briefs.newest(kind) {
                            NavigationLink(value: p) { row(p, fresh: isFresh(p)) }
                        } else if briefs.lastRead != nil {
                            Label("\(kind.rawValue): none found", systemImage: "questionmark.circle").foregroundStyle(.secondary)
                        }
                    }
                }
                if !briefs.latestReports.isEmpty {
                    Section("Other reports") {
                        ForEach(briefs.latestReports) { p in NavigationLink(value: p) { row(p, fresh: nil) } }
                    }
                }
                let latest = Set(briefs.latestReports.map(\.id))
                let older = (briefs.pages.filter { p in briefs.newest(p.kind) != p } + briefs.reports.filter { !latest.contains($0.id) })
                    .sorted { ($0.day, $0.edited) > ($1.day, $1.edited) }.prefix(60)
                if !older.isEmpty {
                    Section("Earlier") {
                        ForEach(Array(older)) { p in NavigationLink(value: p) { row(p, fresh: nil) } }
                    }
                }
            }
        }
        .navigationTitle("Briefs")
        .overlay { if briefs.busy && briefs.pages.isEmpty { ProgressView() } }
        .refreshable { await briefs.refresh() }
        .task { if briefs.checked == nil { await briefs.refresh() } }
    }

    private func isFresh(_ p: BriefStore.Page) -> Bool {
        let now = Date()
        return p.kind == .brief ? p.day == BriefStore.day(now) : p.day >= BriefStore.day(now.addingTimeInterval(-86_400))
    }

    private func row(_ p: BriefStore.Page, fresh: Bool?) -> some View {
        HStack {
            Image(systemName: p.kind == .brief ? "sun.max" : p.kind == .review ? "moon.stars" : "doc.text").foregroundStyle(Theme.accent).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.label)
                Text(p.day).font(Theme.mono).foregroundStyle(.secondary)
            }
            Spacer()
            if fresh == false { Text("OLD").font(Theme.monoSmall).foregroundStyle(Theme.watch) }
        }
    }
}

struct BriefPageView: View {
    @EnvironmentObject var briefs: BriefStore
    @Environment(\.openURL) private var openURL
    let page: BriefStore.Page

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let lines = briefs.lines[page.id] {
                    if lines.isEmpty { Text("This page is empty.").foregroundStyle(.secondary) }
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, l in line(l) }
                } else if briefs.unread.contains(page.id) {
                    Text(briefs.error ?? "Couldn't read this page. Check your signal and pull down on the Briefs list.").foregroundStyle(.secondary)
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(20)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(page.title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            if let url = page.url {
                ToolbarItem { Button { openURL(url) } label: { Image(systemName: "arrow.up.right.square") } }
            }
        }
        .task { await briefs.load(page) }
    }

    @ViewBuilder
    private func line(_ l: BriefStore.Line) -> some View {
        if l.heading > 0 {
            Text(l.text).font(l.heading == 1 ? .title2.weight(.semibold) : l.heading == 2 ? .title3.weight(.semibold) : .headline)
                .padding(.top, 10)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let b = l.bullet { Text(b).foregroundStyle(.secondary) }
                Text(l.text).textSelection(.enabled)
            }
            .font(.callout)
            .padding(.leading, CGFloat(l.indent) * 16)
        }
    }
}
