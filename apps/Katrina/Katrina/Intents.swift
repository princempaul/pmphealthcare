import AppIntents
import Foundation

/// "Hey Siri, ask Katrina PA" — Siri asks what you need, Katrina answers out loud.
struct AskKatrinaIntent: AppIntent {
    static var title: LocalizedStringResource = "Ask Katrina"
    static var description = IntentDescription("Ask Katrina about your projects, Macs, missions, GitHub, websites or clinic systems, and hear the answer.")
    static var openAppWhenRun = false

    @Parameter(title: "Question", requestValueDialog: IntentDialog("What do you need?"))
    var question: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        await Dispatcher.refresh(brain: BrainStore.shared, github: GitHubStore.shared)
        let answer = await ChatStore.shared.reply(to: question, voice: true)
        return .result(dialog: IntentDialog(stringLiteral: VoiceOutput.speakable(answer)))
    }
}

/// "Hey Siri, what needs me in Katrina PA" — the Tower, read out. No AI call, so it's instant and free.
struct WhatNeedsMeIntent: AppIntent {
    static var title: LocalizedStringResource = "What needs me"
    static var description = IntentDescription("Hear what needs you right now across your Macs, missions, GitHub and websites.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let brain = BrainStore.shared, github = GitHubStore.shared, sites = SiteMonitor.shared
        await Dispatcher.refresh(brain: brain, github: github)
        await sites.refresh()
        let items = TowerBoard.needsYou(brain: brain, github: github, sites: sites).filter { $0.level != .info }
        let live = TowerBoard.inFlight(brain: brain, github: github).count
        var text: String
        if items.isEmpty {
            text = "All clear. Nothing needs you right now."
        } else {
            let top = items.prefix(3).map { $0.title }.joined(separator: ". ")
            text = "\(items.count) thing\(items.count == 1 ? "" : "s") need\(items.count == 1 ? "s" : "") you. \(top)."
            if items.count > 3 { text += " And \(items.count - 3) more in the Tower." }
        }
        if live > 0 { text += " \(live) in flight." }
        return .result(dialog: IntentDialog(stringLiteral: VoiceOutput.speakable(text)))
    }
}

/// "Hey Siri, talk to Katrina PA" — opens straight into Talk mode.
struct TalkToKatrinaIntent: AppIntent {
    static var title: LocalizedStringResource = "Talk to Katrina"
    static var description = IntentDescription("Open Katrina in hands-free Talk mode.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: "talk.open")
        return .result()
    }
}

/// "Hey Siri, read my brief in Katrina PA" — this morning's operator brief, read out. No AI call.
struct ReadBriefIntent: AppIntent {
    static var title: LocalizedStringResource = "Read my brief"
    static var description = IntentDescription("Hear this morning's operator brief and what last night's review says needs you.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = BriefStore.shared
        guard store.hasToken else {
            return .result(dialog: "Add a Notion token in Katrina's Settings first, then I can read your brief.")
        }
        await store.refresh()
        var text = ""
        if let review = store.newest(.review) {
            let needs = store.needsPaul(in: review)
            if !needs.isEmpty { text += "From the nightly review, \(needs.count) need you. " + needs.joined(separator: ". ") + ". " }
        }
        if let brief = store.newest(.brief) {
            let body = store.plainText(brief).replacingOccurrences(of: "# ", with: "").replacingOccurrences(of: "•", with: "")
            text += "Brief for \(brief.day). " + String(body.prefix(600))
        }
        if text.isEmpty { text = store.error ?? "I couldn't find a brief in Notion." }
        return .result(dialog: IntentDialog(stringLiteral: VoiceOutput.speakable(text)))
    }
}

/// "Hey Siri, what's due in Katrina PA" — the next deadlines, read out.
struct WhatsDueIntent: AppIntent {
    static var title: LocalizedStringResource = "What's due"
    static var description = IntentDescription("Hear your next renewals and filing dates.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let items = DeadlineStore.shared.items.prefix(3)
        guard !items.isEmpty else { return .result(dialog: "No deadlines are saved yet. Add them from the Tower.") }
        let text = items.map { "\($0.title), \(DeadlineStore.phrase(DeadlineStore.days(until: $0.due)))" }.joined(separator: ". ")
        return .result(dialog: IntentDialog(stringLiteral: VoiceOutput.speakable(text + ".")))
    }
}

struct KatrinaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskKatrinaIntent(),
                    phrases: ["Ask \(.applicationName)", "Ask \(.applicationName) something", "Hey \(.applicationName)"],
                    shortTitle: "Ask Katrina", systemImageName: "sparkles")
        AppShortcut(intent: WhatNeedsMeIntent(),
                    phrases: ["What needs me in \(.applicationName)", "\(.applicationName) status", "Check \(.applicationName)"],
                    shortTitle: "What needs me", systemImageName: "dot.radiowaves.left.and.right")
        AppShortcut(intent: ReadBriefIntent(),
                    phrases: ["Read my brief in \(.applicationName)", "\(.applicationName) brief", "What's my brief in \(.applicationName)"],
                    shortTitle: "Read my brief", systemImageName: "newspaper")
        AppShortcut(intent: WhatsDueIntent(),
                    phrases: ["What's due in \(.applicationName)", "\(.applicationName) deadlines"],
                    shortTitle: "What's due", systemImageName: "calendar.badge.clock")
        AppShortcut(intent: TalkToKatrinaIntent(),
                    phrases: ["Talk to \(.applicationName)", "Open \(.applicationName) talk mode"],
                    shortTitle: "Talk to Katrina", systemImageName: "waveform")
    }
}
