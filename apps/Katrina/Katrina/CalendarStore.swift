import EventKit
import Foundation

/// Today and tomorrow from the calendars already on this device. Nothing here leaves the phone:
/// event titles are shown on screen only, never sent to Claude and never put in a notification.
@MainActor
final class CalendarStore: ObservableObject {
    static let shared = CalendarStore()

    struct Item: Identifiable, Hashable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let allDay: Bool
        let calendar: String
        var clash = false
    }

    @Published private(set) var today: [Item] = []
    @Published private(set) var tomorrow: [Item] = []
    @Published private(set) var denied = false
    @Published private(set) var enabled = UserDefaults.standard.bool(forKey: "calendar.on")

    private let store = EKEventStore()
    private var watching = false

    private var authorized: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    func turnOn() async {
        let ok = (try? await store.requestFullAccessToEvents()) ?? false
        denied = !ok
        setEnabled(ok)
    }

    func turnOff() { setEnabled(false) }

    private func setEnabled(_ on: Bool) {
        enabled = on
        UserDefaults.standard.set(on, forKey: "calendar.on")
        reload()
    }

    func reload() {
        guard enabled, authorized else { today = []; tomorrow = []; return }
        if !watching {
            watching = true
            NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.reload() }
            }
        }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        guard let mid = cal.date(byAdding: .day, value: 1, to: start), let end = cal.date(byAdding: .day, value: 2, to: start) else { return }
        today = items(from: start, to: mid)
        tomorrow = items(from: mid, to: end)
    }

    private func items(from: Date, to: Date) -> [Item] {
        var seen = Set<String>()
        var out: [Item] = []
        let found = store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil))
        for e in found where e.status != .canceled {
            let title = (e.title ?? "").isEmpty ? "Busy" : (e.title ?? "Busy")
            let key = "\(title)|\(e.startDate.timeIntervalSince1970)|\(e.endDate.timeIntervalSince1970)"
            guard seen.insert(key).inserted else { continue }   // the same event on two calendars
            out.append(Item(id: key, title: title, start: e.startDate, end: e.endDate, allDay: e.isAllDay, calendar: e.calendar?.title ?? ""))
        }
        out.sort { ($0.allDay ? 0 : 1, $0.start) < ($1.allDay ? 0 : 1, $1.start) }
        // Two timed events that overlap. All-day entries (holidays, old vacation blocks) don't count.
        for i in out.indices where !out[i].allDay {
            for j in out.indices where j > i && !out[j].allDay && out[i].start < out[j].end && out[j].start < out[i].end {
                out[i].clash = true
                out[j].clash = true
            }
        }
        return out
    }

    /// Times only. Titles stay off the Tower board because the board is also read out to Katrina.
    func towerItems(now: Date = Date()) -> [TowerItem] {
        guard enabled else { return [] }
        var out: [TowerItem] = []
        for (label, list) in [("today", today), ("tomorrow", tomorrow)] {
            let clashing = list.filter { $0.clash && $0.end > now }
            guard clashing.count > 1, let first = clashing.first else { continue }
            let spans = clashing.prefix(3).map { "\(Self.time($0.start))–\(Self.time($0.end))" }.joined(separator: ", ")
            out.append(TowerItem(id: "clash-\(label)-\(Int(first.start.timeIntervalSince1970))-\(clashing.count)", level: .watch,
                                 icon: "calendar.badge.exclamationmark", title: "\(clashing.count) calendar entries overlap \(label)",
                                 detail: "\(spans). See the Today card for which.", source: "Calendar"))
        }
        return out
    }

    static func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
}
