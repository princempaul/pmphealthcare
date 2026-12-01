import SwiftUI

/// One continuing-education entry. Kept on this device only; never a patient detail.
struct LearningEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var date = Date()
    var topic = ""
    var hours = 1.0
    var reflection = ""
}

enum LearningLog {
    private static let key = "np.learning"

    static func load() -> [LearningEntry] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return ((try? JSONDecoder().decode([LearningEntry].self, from: data)) ?? []).sorted { $0.date > $1.date }
    }

    static func save(_ entries: [LearningEntry]) {
        if let data = try? JSONEncoder().encode(entries) { UserDefaults.standard.set(data, forKey: key) }
    }

    static func text(_ entries: [LearningEntry]) -> String {
        entries.map { e in
            let hours = e.hours == e.hours.rounded() ? String(Int(e.hours)) : String(format: "%.1f", e.hours)
            return "\(e.date.formatted(date: .abbreviated, time: .omitted)) · \(hours) h · \(e.topic)" + (e.reflection.isEmpty ? "" : "\n  \(e.reflection)")
        }.joined(separator: "\n")
    }
}

/// A learning log for the College's quality assurance: what Paul learned, when, how long, and what changes.
struct NPLearningLogView: View {
    @State private var entries = LearningLog.load()
    @State private var adding = false
    @State private var copied = false

    private var thisYear: Double {
        let year = Calendar.current.component(.year, from: Date())
        return entries.filter { Calendar.current.component(.year, from: $0.date) == year }.reduce(0) { $0 + $1.hours }
    }

    var body: some View {
        List {
            Section {
                LabeledContent("This year", value: String(format: "%.1f hours", thisYear))
                LabeledContent("Entries", value: "\(entries.count)")
            }
            Section {
                if entries.isEmpty {
                    Text("Nothing logged yet. Add a course, a guideline you read, or a case review with the details taken out.")
                        .foregroundStyle(.secondary)
                }
                ForEach(entries) { e in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.topic).font(.subheadline.weight(.semibold))
                        Text("\(e.date.formatted(date: .abbreviated, time: .omitted)) · \(String(format: "%.1f", e.hours)) h")
                            .font(.caption).foregroundStyle(.secondary)
                        if !e.reflection.isEmpty { Text(e.reflection).font(.footnote) }
                    }
                    .padding(.vertical, 2)
                }
                .onDelete { offsets in
                    entries.remove(atOffsets: offsets)
                    LearningLog.save(entries)
                }
            }
            if !entries.isEmpty {
                Section {
                    Button {
                        Clipboard.copy(LearningLog.text(entries))
                        copied = true
                    } label: { Label(copied ? Clipboard.copiedLabel : "Copy the whole log", systemImage: copied ? "checkmark" : "doc.on.doc") }
                } footer: { Text("Kept on this device only. Swipe an entry to delete it.") }
            }
        }
        .navigationTitle("Learning log")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Label("Add", systemImage: "plus") } }
        }
        .sheet(isPresented: $adding) {
            LearningEntryEditor { entry in
                entries.insert(entry, at: 0)
                entries.sort { $0.date > $1.date }
                LearningLog.save(entries)
                copied = false
            }
        }
    }
}

private struct LearningEntryEditor: View {
    let onSave: (LearningEntry) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var entry = LearningEntry()
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What you learned (course, guideline, topic)", text: $entry.topic, axis: .vertical).lineLimit(1...3)
                    DatePicker("Date", selection: $entry.date, in: ...Date(), displayedComponents: .date)
                    Stepper(value: $entry.hours, in: 0.5...40, step: 0.5) {
                        LabeledContent("Hours", value: String(format: "%.1f", entry.hours))
                    }
                }
                Section {
                    TextField("What it changes in your practice", text: $entry.reflection, axis: .vertical).lineLimit(3...8)
                } header: { Text("Reflection") } footer: {
                    Text("No patient details. Write \"a case of…\" without anything that could identify the person.")
                }
                if let problem { Section { Text(problem).foregroundStyle(Theme.action) } }
            }
            .formStyle(.grouped)
            .navigationTitle("New entry")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let text = entry.topic + " " + entry.reflection
                        if Privacy.looksLikeIdentifier(text) {
                            problem = "That looks like it has identifying detail (a name, date of birth, health card number, phone, email, postal code or room). Take it out, then save."
                        } else {
                            entry.topic = entry.topic.trimmingCharacters(in: .whitespacesAndNewlines)
                            onSave(entry)
                            dismiss()
                        }
                    }
                    .disabled(entry.topic.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
