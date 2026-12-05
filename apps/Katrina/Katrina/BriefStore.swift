import Foundation

/// The morning operator brief and the nightly review, read from Notion ("PMP Operator / Briefs").
/// Read-only: this never writes to Notion. The token is a Notion integration secret kept in the Keychain.
@MainActor
final class BriefStore: ObservableObject {
    static let shared = BriefStore()

    struct Page: Identifiable, Hashable, Codable {
        enum Kind: String, CaseIterable, Codable {
            case brief = "Operator brief", review = "Nightly review", other = "Report"
            /// The two the Tower watches for.
            static let core: [Kind] = [.brief, .review]
        }
        let id: String
        let kind: Kind
        let day: String              // YYYY-MM-DD, taken from the page title
        let url: URL?
        var edited: String = ""      // ISO time from Notion; settles which of two same-day pages is newer
        var name: String = ""        // for other reports: the title before the date, e.g. "SEO Sprint"
        var label: String { name.isEmpty ? kind.rawValue : name }
        var title: String { "\(label) · \(day)" }
    }

    struct Line: Hashable, Codable {
        var heading = 0              // 0 = body text, 1...3 = heading level
        var bullet: String? = nil
        var indent = 0
        var text: String
    }

    @Published private(set) var pages: [Page] = []
    /// Everything else the agents file in Notion with a dated title: site checks, SEO sprints, the money close.
    @Published private(set) var reports: [Page] = []
    @Published private(set) var lines: [String: [Line]] = [:]
    @Published private(set) var checked: Date?
    @Published private(set) var error: String?
    @Published private(set) var busy = false
    @Published private(set) var hasToken = Keychain.notionToken != nil

    /// Goes up when the token changes, so an answer for the old token is thrown away.
    private var generation = 0
    /// The Notion page the briefs live under. Other reports are taken from the same place only.
    private var home: String?

    /// The last briefs read, kept on the device so they open with no signal. Briefs hold no patient detail.
    private struct Saved: Codable { var pages: [Page]; var reports: [Page]?; var lines: [String: [Line]]; var read: Date }
    private static var cacheFile: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("briefs.json")
    }
    /// When the copy on screen was read from Notion, this session or an earlier one.
    @Published private(set) var lastRead: Date?

    private init() {
        guard hasToken, let f = Self.cacheFile, let d = try? Data(contentsOf: f),
              let saved = try? JSONDecoder().decode(Saved.self, from: d) else { return }
        pages = saved.pages; reports = saved.reports ?? []; lines = saved.lines; lastRead = saved.read
    }

    private func save() {
        guard let f = Self.cacheFile else { return }
        let keep = Set(Page.Kind.core.compactMap { newest($0)?.id } + latestReports.map(\.id))
        let saved = Saved(pages: pages, reports: reports, lines: lines.filter { keep.contains($0.key) }, read: lastRead ?? Date())
        try? FileManager.default.createDirectory(at: f.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(saved).write(to: f, options: [.atomic, .completeFileProtection])
    }

    func newest(_ kind: Page.Kind) -> Page? { pages.first { $0.kind == kind } }

    /// The newest page of each other report, most recent first.
    var latestReports: [Page] {
        var seen = Set<String>()
        return reports.filter { seen.insert($0.name.lowercased()).inserted }
    }

    func setToken(_ t: String?) {
        let clean = t?.trimmingCharacters(in: .whitespacesAndNewlines)
        Keychain.notionToken = (clean?.isEmpty ?? true) ? nil : clean
        hasToken = Keychain.notionToken != nil
        generation += 1
        busy = false
        pages = []; reports = []; lines = [:]; unread = []; checked = nil; lastRead = nil; error = nil
        if let f = Self.cacheFile { try? FileManager.default.removeItem(at: f) }
    }

    // MARK: loading

    func refresh() async {
        guard hasToken, !busy else { return }
        busy = true
        let gen = generation
        defer { if gen == generation { busy = false } }
        do {
            var found: [Page] = []
            for kind in Page.Kind.core { found += try await search(kind) }
            guard gen == generation else { return }
            pages = found.sorted { ($0.day, $0.edited, $0.kind.rawValue) > ($1.day, $1.edited, $1.kind.rawValue) }
            checked = Date()
            error = nil
            // The two that matter are re-read every time: today's brief can be edited during the day.
            for kind in Page.Kind.core { if let p = newest(kind) { await load(p, force: true) } }
            guard gen == generation else { return }
            // The rest of the agents' output. A failure here never hides the brief.
            if let more = try? await otherReports(), gen == generation {
                reports = more
                for p in latestReports.prefix(8) { await load(p) }
            }
            guard gen == generation else { return }
            lastRead = checked
            save()
        } catch let f as Failure {
            if gen == generation { error = f.message }
        } catch {
            // No signal is not a Notion problem. Keep what is on screen.
        }
    }

    /// Pages whose text Notion refused or the network dropped, so the screen can say so instead of "empty".
    @Published private(set) var unread: Set<String> = []

    func load(_ page: Page, force: Bool = false) async {
        if !force, lines[page.id] != nil { return }
        let gen = generation
        let budget = Budget()
        do {
            var out = try await children(of: page.id, indent: 0, depth: 0, budget: budget)
            guard gen == generation else { return }
            if budget.spent { out.append(Line(text: "[Cut short here. Open the page in Notion for the rest.]")) }
            lines[page.id] = out
            unread.remove(page.id)
        } catch {
            guard gen == generation else { return }
            if lines[page.id] == nil { unread.insert(page.id) }
            if let f = error as? Failure { self.error = f.message }
        }
    }

    /// One per load, so two pages loading at once can't eat each other's allowance.
    private final class Budget { var left = 40; var spent = false }

    /// Lines that look like patient detail or an identifier are dropped, because this text is read aloud,
    /// shown on a lock screen and sent to the chat model.
    func plainText(_ page: Page) -> String {
        (lines[page.id] ?? []).filter { !Privacy.looksLikePatientDetail($0.text) && !Privacy.looksLikeIdentifier($0.text) }.map { l in
            String(repeating: "  ", count: l.indent) + (l.heading > 0 ? "# " : "") + (l.bullet.map { $0 + " " } ?? "") + l.text
        }.joined(separator: "\n")
    }

    // MARK: what the Tower shows

    /// The "Needs Paul" lines of a review or brief: the bullets under a line that starts with those words,
    /// up to the next heading. This is how mail, calendar and account findings from the cloud reach the Tower.
    func needsPaul(in page: Page) -> [String] {
        var out: [String] = []
        var inside = false
        for l in lines[page.id] ?? [] {
            let t = l.text.trimmingCharacters(in: .whitespaces)
            let low = t.lowercased()
            // A header is a heading or a plain line, never a bullet ("Needs your signature on X" is an item).
            if l.bullet == nil, low.hasPrefix("needs paul") || low.hasPrefix("needs you") {
                inside = true
                // "Needs Paul: renew the domain" on one line
                if let colon = t.firstIndex(of: ":") {
                    let rest = t[t.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    let r = rest.lowercased()
                    if rest.count > 3, !["none", "none.", "nothing", "nothing.", "nil", "n/a"].contains(r),
                       !Privacy.looksLikePatientDetail(rest), !Privacy.looksLikeIdentifier(rest) { out.append(rest) }
                }
                continue
            }
            guard inside else { continue }
            if l.heading > 0 || (l.bullet == nil && l.indent == 0 && t.count < 40 && !t.isEmpty) { break }
            // "Watch", "Changed today" and "Checked" are the sections that follow, however they are laid out.
            if l.bullet == nil, ["watch", "changed", "checked"].contains(where: { low.hasPrefix($0) }) { break }
            guard l.bullet != nil, l.indent <= 1, t.count > 3 else { continue }
            if ["none", "none.", "nothing", "nothing.", "nil", "n/a"].contains(low) { continue }
            if Privacy.looksLikePatientDetail(t) || Privacy.looksLikeIdentifier(t) { continue }
            out.append(t)
        }
        return Array(out.prefix(5))
    }

    /// Empty until Notion has answered once, so a phone with no signal never reports a missing brief.
    func towerItems(now: Date = Date()) -> [TowerItem] {
        guard hasToken else { return [] }
        if let error {
            return [TowerItem(id: "brief-error-\(error)", level: .watch, icon: "newspaper", title: "Briefs can't be read from Notion",
                              detail: error, source: "Briefs", tap: .settings)]
        }
        // Only judge "missing" on a list read in the last hour. An old list would cry wolf.
        guard let checked, now.timeIntervalSince(checked) < 3600 else { return [] }
        if pages.isEmpty {
            return [TowerItem(id: "brief-none", level: .watch, icon: "newspaper", title: "The Notion token can't see your briefs",
                              detail: "In Notion, open PMP Operator, then Connections, and add the integration this token belongs to.",
                              source: "Briefs", tap: .settings)]
        }
        var out: [TowerItem] = []
        let today = Self.day(now), yesterday = Self.day(now.addingTimeInterval(-86_400))
        // What last night's review said needs Paul, while that review is still the current one.
        if let review = newest(.review), review.day >= yesterday {
            for text in needsPaul(in: review) {
                out.append(TowerItem(id: "np-\(review.day)-\(text.count)-\(text.prefix(60))", level: .action, icon: "moon.stars",
                                     title: text, detail: "From the nightly review of \(review.day)", source: "Nightly review",
                                     tap: review.url.map { .open($0) }))
            }
        }
        let hour = Self.toronto.component(.hour, from: now)
        if hour >= 8, newest(.brief)?.day != today {
            out.append(TowerItem(id: "brief-missing-\(today)", level: .watch, icon: "newspaper",
                                 title: "No operator brief today",
                                 detail: "The newest one in Notion is \(newest(.brief)?.day ?? "none"). The morning task may not have run.",
                                 source: "Briefs"))
        }
        if let last = newest(.review)?.day, last < yesterday, hour >= 8 {
            out.append(TowerItem(id: "review-missing-\(last)", level: .watch, icon: "moon.zzz",
                                 title: "The nightly review hasn't run since \(last)",
                                 detail: "It should write one page a night. Ask Katrina in a Claude session to check the scheduled task.",
                                 source: "Briefs"))
        }
        return out
    }

    private static let toronto: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Toronto") ?? .current
        return c
    }()

    static func day(_ d: Date) -> String {
        let c = toronto.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: Notion

    private struct Failure: Error { let message: String }

    private func call(_ path: String, body: [String: Any]? = nil) async throws -> [String: Any] {
        guard let token = Keychain.notionToken, let url = URL(string: "https://api.notion.com/v1/" + path) else {
            throw Failure(message: "No Notion token saved.")
        }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("2022-06-28", forHTTPHeaderField: "Notion-Version")
        if let body {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else {
            switch code {
            case 401: throw Failure(message: "Notion didn't accept the token. Save a new one in Settings.")
            case 429: throw Failure(message: "Notion asked the app to slow down. It will try again shortly.")
            default: throw Failure(message: "Notion answered with HTTP \(code).")
            }
        }
        return (try JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    private func search(_ kind: Page.Kind) async throws -> [Page] {
        var out: [Page] = []
        var cursor: String?
        var rounds = 0
        repeat {
            var body: [String: Any] = [
                "query": kind.rawValue,
                "filter": ["property": "object", "value": "page"],
                "sort": ["direction": "descending", "timestamp": "last_edited_time"],
                "page_size": 50,
            ]
            if let cursor { body["start_cursor"] = cursor }
            let json = try await call("search", body: body)
            for r in json["results"] as? [[String: Any]] ?? [] {
                guard let id = r["id"] as? String, let title = Self.title(of: r), title.hasPrefix(kind.rawValue) else { continue }
                if kind == .brief, home == nil, title.wholeMatch(of: #/.+\d{4}-\d{2}-\d{2}/#) != nil { home = Self.parent(of: r) }
                // "Operator brief — 2026-12-03". Anything without a date at the end (the run reference page) is skipped.
                let day = String(title.suffix(10))
                guard day.wholeMatch(of: #/\d{4}-\d{2}-\d{2}/#) != nil else { continue }
                out.append(Page(id: id, kind: kind, day: day, url: (r["url"] as? String).flatMap(URL.init(string:)),
                                edited: r["last_edited_time"] as? String ?? ""))
            }
            cursor = (json["has_more"] as? Bool ?? false) ? json["next_cursor"] as? String : nil
            rounds += 1
            // Stop once a few dated pages are in hand; the newest are first.
        } while cursor != nil && rounds < 4 && out.count < 10
        return out
    }

    /// Recently edited pages whose title ends in a date, minus the two core kinds.
    private func otherReports() async throws -> [Page] {
        var out: [Page] = []
        var cursor: String?
        var rounds = 0
        let core = Page.Kind.core.map(\.rawValue)
        // Without a known home there is no safe way to tell an agent report from any other dated page.
        guard let home else { return [] }
        repeat {
            var body: [String: Any] = [
                "filter": ["property": "object", "value": "page"],
                "sort": ["direction": "descending", "timestamp": "last_edited_time"],
                "page_size": 100,
            ]
            if let cursor { body["start_cursor"] = cursor }
            let json = try await call("search", body: body)
            for r in json["results"] as? [[String: Any]] ?? [] {
                guard let id = r["id"] as? String, let title = Self.title(of: r),
                      let m = title.wholeMatch(of: #/(.+?)\s*[—–-]\s*(\d{4}-\d{2}-\d{2})/#) else { continue }
                let name = String(m.1).trimmingCharacters(in: .whitespaces)
                guard !name.isEmpty, !core.contains(where: { name.hasPrefix($0) }), Self.parent(of: r) == home else { continue }
                out.append(Page(id: id, kind: .other, day: String(m.2), url: (r["url"] as? String).flatMap(URL.init(string:)),
                                edited: r["last_edited_time"] as? String ?? "", name: name))
            }
            cursor = (json["has_more"] as? Bool ?? false) ? json["next_cursor"] as? String : nil
            rounds += 1
        } while cursor != nil && rounds < 5
        return Array(out.sorted { ($0.day, $0.edited) > ($1.day, $1.edited) }.prefix(80))
    }

    private static func parent(of page: [String: Any]) -> String? {
        let p = page["parent"] as? [String: Any] ?? [:]
        return (p["page_id"] ?? p["database_id"] ?? p["data_source_id"]) as? String
    }

    private static func title(of page: [String: Any]) -> String? {
        let props = page["properties"] as? [String: Any] ?? [:]
        for case let p as [String: Any] in props.values where p["type"] as? String == "title" {
            return rich(p["title"]).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    private static func rich(_ any: Any?) -> String {
        (any as? [[String: Any]] ?? []).compactMap { $0["plain_text"] as? String }.joined()
    }

    /// Blocks under a page or block, as flat lines. Bounded: 40 requests a page and three levels of nesting.
    private func children(of id: String, indent: Int, depth: Int, budget: Budget) async throws -> [Line] {
        var out: [Line] = []
        var cursor: String?
        var number = 0
        repeat {
            guard budget.left > 0 else { budget.spent = true; break }
            budget.left -= 1
            let json = try await call("blocks/\(id)/children?page_size=100" + (cursor.map { "&start_cursor=\($0)" } ?? ""))
            for b in json["results"] as? [[String: Any]] ?? [] {
                guard let type = b["type"] as? String else { continue }
                let body = b[type] as? [String: Any] ?? [:]
                let text = Self.rich(body["rich_text"])
                if type != "numbered_list_item" { number = 0 }
                switch type {
                case "heading_1": out.append(Line(heading: 1, indent: indent, text: text))
                case "heading_2": out.append(Line(heading: 2, indent: indent, text: text))
                case "heading_3": out.append(Line(heading: 3, indent: indent, text: text))
                case "bulleted_list_item", "toggle": out.append(Line(bullet: "•", indent: indent, text: text))
                case "numbered_list_item": number += 1; out.append(Line(bullet: "\(number).", indent: indent, text: text))
                case "to_do": out.append(Line(bullet: (body["checked"] as? Bool ?? false) ? "☑" : "☐", indent: indent, text: text))
                case "divider": out.append(Line(indent: indent, text: "———"))
                case "table_row":
                    let cells = (body["cells"] as? [Any] ?? []).map { Self.rich($0) }
                    out.append(Line(indent: indent, text: cells.joined(separator: "  |  ")))
                case "child_page": out.append(Line(bullet: "→", indent: indent, text: body["title"] as? String ?? "Page"))
                default: if !text.isEmpty { out.append(Line(indent: indent, text: text)) }
                }
                if b["has_children"] as? Bool ?? false, type != "child_page", depth < 3, let child = b["id"] as? String {
                    let flat = ["table", "column_list", "column", "synced_block"].contains(type)
                    out += try await children(of: child, indent: indent + (flat ? 0 : 1), depth: depth + 1, budget: budget)
                }
            }
            cursor = (json["has_more"] as? Bool ?? false) ? json["next_cursor"] as? String : nil
        } while cursor != nil
        return out
    }
}
