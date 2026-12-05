import SwiftUI

struct SearchRoute: Hashable {}

/// One box over everything the app holds: projects, notes, alerts, missions, briefs and reports, deadlines, today.
/// It searches what is already on the device. Nothing is sent anywhere.
struct SearchView: View {
    @EnvironmentObject var brain: BrainStore
    @EnvironmentObject var briefs: BriefStore
    @EnvironmentObject var deadlines: DeadlineStore
    @EnvironmentObject var calendar: CalendarStore
    @State private var query = ""

    struct Hit: Identifiable {
        let id: String
        let group: String
        let title: String
        let detail: String
        var page: BriefStore.Page? = nil
    }

    private var hits: [Hit] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty, query.count >= 2 else { return [] }
        func match(_ s: String) -> Bool { let l = s.lowercased(); return words.allSatisfy { l.contains($0) } }
        var out: [Hit] = []
        for p in brain.projects where match("\(p.project.name) \(p.project.category ?? "") \(p.project.path)") {
            out.append(Hit(id: "p-\(p.machine)-\(p.project.path)", group: "Projects", title: p.project.name,
                           detail: "\(p.project.category ?? "") · \(p.machine)"))
        }
        for n in brain.notes where match("\(n.topic) \(n.text)") {
            out.append(Hit(id: "n-\(n.created)-\(n.text.prefix(30))", group: "Notes", title: n.text, detail: "\(n.topic) · \(n.created.prefix(10))"))
        }
        for a in brain.alerts where match("\(a.area) \(a.message)") {
            out.append(Hit(id: "a-\(a.machine)-\(a.area)-\(a.message)", group: "Alerts", title: a.message, detail: "\(a.area) · \(a.machine)"))
        }
        for m in brain.missions where match("\(m.mission.title) \(m.mission.prompt ?? "") \(m.mission.projectName ?? "")") {
            out.append(Hit(id: "m-\(m.mission.id)", group: "Missions", title: m.mission.title,
                           detail: "\(m.mission.state) · \(m.mission.projectName ?? "") · \(m.machine)"))
        }
        for d in deadlines.items where match("\(d.title) \(d.note)") {
            out.append(Hit(id: "d-\(d.id)", group: "Deadlines", title: d.title,
                           detail: "\(d.due.formatted(date: .abbreviated, time: .omitted)) · \(DeadlineStore.phrase(DeadlineStore.days(until: d.due)))"))
        }
        for e in calendar.today + calendar.tomorrow where match(e.title) {
            out.append(Hit(id: "e-\(e.id)", group: "Calendar", title: e.title,
                           detail: e.start.formatted(date: .abbreviated, time: e.allDay ? .omitted : .shortened)))
        }
        for page in briefs.pages + briefs.reports {
            guard let lines = briefs.lines[page.id] else { continue }
            if let l = lines.first(where: { match($0.text) }) {
                out.append(Hit(id: "b-\(page.id)", group: "Briefs and reports", title: page.title, detail: l.text, page: page))
            } else if match(page.title) {
                out.append(Hit(id: "b-\(page.id)", group: "Briefs and reports", title: page.title, detail: "", page: page))
            }
        }
        return Array(out.prefix(120))
    }

    var body: some View {
        let found = hits
        let groups = Dictionary(grouping: found, by: \.group)
        List {
            if query.count < 2 {
                Text("Search projects, notes, alerts, missions, briefs and reports, deadlines and today's calendar. It looks only at what is on this device.")
                    .font(.callout).foregroundStyle(.secondary)
            } else if found.isEmpty {
                Text("Nothing matches \u{201C}\(query)\u{201D}.").foregroundStyle(.secondary)
            }
            ForEach(groups.keys.sorted(), id: \.self) { g in
                Section(g) {
                    ForEach(groups[g] ?? []) { h in
                        if let p = h.page {
                            NavigationLink(value: p) { row(h) }
                        } else {
                            row(h)
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search everything")
        .navigationTitle("Search")
    }

    private func row(_ h: Hit) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(h.title).lineLimit(2)
            if !h.detail.isEmpty { Text(h.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
        }
    }
}
