import Foundation
import UserNotifications

/// A date Paul can't miss: a registration renewal, a corporate filing, an insurance term, a membership.
struct Deadline: Identifiable, Codable, Hashable {
    var id = UUID().uuidString
    var title: String
    var due: Date
    var yearly = true
    var note = ""
}

/// Kept on this device only. Reminders are local notifications at 30, 7 and 1 day before, 9 am.
@MainActor
final class DeadlineStore: ObservableObject {
    static let shared = DeadlineStore()
    static let suggestions = ["CNO registration renewal", "Liability protection renewal", "Bluewater annual return",
                              "PMP Healthcare annual return", "HST return", "Corporate tax return", "Payroll remittance",
                              "Apple Developer membership", "Domain renewals", "Business insurance", "Lease renewal"]
    private static let key = "deadlines.v1"
    private static let leads = [30, 7, 1]

    @Published private(set) var items: [Deadline] = []

    private init() {
        if let d = UserDefaults.standard.data(forKey: Self.key), let saved = try? JSONDecoder().decode([Deadline].self, from: d) {
            items = saved.sorted { $0.due < $1.due }
        }
    }

    /// Returns a reason when the title looks like it holds a health number or other identifier.
    @discardableResult
    func save(_ d: Deadline) -> String? {
        var d = d
        d.title = d.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !d.title.isEmpty else { return "Give it a name." }
        if Privacy.looksLikeIdentifier(d.title) || Privacy.looksLikeIdentifier(d.note) {
            return "That looks like a personal identifier. Keep deadlines to business and licence dates."
        }
        if !items.contains(where: { $0.id == d.id }), items.count >= 20 {
            return "Twenty is the limit, so every reminder can be scheduled. Remove one you no longer need."
        }
        items.removeAll { $0.id == d.id }
        items.append(d)
        // Reminders need permission even when Tower alerts are switched off.
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        persist()
        return nil
    }

    func delete(_ d: Deadline) {
        items.removeAll { $0.id == d.id }
        persist(removed: [d.id])
    }

    /// Done for this cycle: a yearly one moves ahead a year, a one-off is removed.
    func markDone(_ d: Deadline) {
        guard d.yearly, let next = Calendar.current.date(byAdding: .year, value: 1, to: d.due) else { delete(d); return }
        var moved = d
        moved.due = next
        save(moved)
    }

    static func days(until date: Date, from now: Date = Date()) -> Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
    }

    static func phrase(_ days: Int) -> String {
        days < 0 ? "\(-days) day\(days == -1 ? "" : "s") overdue" : days == 0 ? "due today" : days == 1 ? "due tomorrow" : "in \(days) days"
    }

    func towerItems(now: Date = Date()) -> [TowerItem] {
        items.compactMap { d in
            let n = Self.days(until: d.due, from: now)
            guard n <= 14 else { return nil }
            let urgent = n <= 3
            return TowerItem(id: "due-\(d.id)-\(urgent ? "soon" : "near")-\(Int(d.due.timeIntervalSince1970))", level: urgent ? .action : .watch,
                             icon: "calendar.badge.clock", title: "\(d.title): \(Self.phrase(n))",
                             detail: d.due.formatted(date: .long, time: .omitted), source: "Deadlines")
        }
    }

    private func persist(removed: [String] = []) {
        items.sort { $0.due < $1.due }
        if let d = try? JSONEncoder().encode(items) { UserDefaults.standard.set(d, forKey: Self.key) }
        let center = UNUserNotificationCenter.current()
        let ids = (items.map(\.id) + removed).flatMap { id in Self.leads.map { "deadline-\(id)-\($0)" } }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        let cal = Calendar.current
        for d in items {
            for lead in Self.leads {
                guard let day = cal.date(byAdding: .day, value: -lead, to: d.due) else { continue }
                var parts = cal.dateComponents([.year, .month, .day], from: day)
                parts.hour = 9
                guard let fire = cal.date(from: parts), fire > Date() else { continue }
                let c = UNMutableNotificationContent()
                c.title = d.title
                c.body = lead == 1 ? "Due tomorrow." : "Due in \(lead) days, on \(d.due.formatted(date: .long, time: .omitted))."
                c.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                center.add(UNNotificationRequest(identifier: "deadline-\(d.id)-\(lead)", content: c, trigger: trigger))
            }
        }
    }
}
