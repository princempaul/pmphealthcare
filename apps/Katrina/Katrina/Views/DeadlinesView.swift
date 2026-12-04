import SwiftUI

struct DeadlinesRoute: Hashable {}

/// Renewals and filings with a countdown. Device only.
struct DeadlinesView: View {
    @EnvironmentObject var deadlines: DeadlineStore
    @State private var editing: Deadline?

    var body: some View {
        List {
            if deadlines.items.isEmpty {
                Section {
                    Text("Add the dates you can't miss: your registration renewal, corporate filings, insurance, memberships. Katrina reminds you 30, 7 and 1 day before, and the Tower shows anything within two weeks.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            ForEach(deadlines.items) { d in
                let n = DeadlineStore.days(until: d.due)
                Button { editing = d } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(d.title).foregroundStyle(.primary)
                            Text(d.due.formatted(date: .abbreviated, time: .omitted) + (d.yearly ? " · yearly" : ""))
                                .font(.caption).foregroundStyle(.secondary)
                            if !d.note.isEmpty { Text(d.note).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                        }
                        Spacer()
                        Text(DeadlineStore.phrase(n)).font(Theme.monoSmall)
                            .foregroundStyle(n <= 3 ? Theme.action : n <= 14 ? Theme.watch : .secondary)
                    }
                }
                .contextMenu {
                    Button(d.yearly ? "Done this year" : "Done") { deadlines.markDone(d) }
                    Button("Delete", role: .destructive) { deadlines.delete(d) }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", role: .destructive) { deadlines.delete(d) }
                    Button(d.yearly ? "Done this year" : "Done") { deadlines.markDone(d) }.tint(Theme.ok)
                }
            }
        }
        .navigationTitle("Deadlines")
        .toolbar {
            ToolbarItem {
                Button { editing = Deadline(title: "", due: Date().addingTimeInterval(30 * 86_400)) } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editing) { d in DeadlineEditor(draft: d) }
    }
}

struct DeadlineEditor: View {
    @EnvironmentObject var deadlines: DeadlineStore
    @Environment(\.dismiss) private var dismiss
    @State var draft: Deadline
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What is due", text: $draft.title)
                    Menu("Common ones") {
                        ForEach(DeadlineStore.suggestions, id: \.self) { s in Button(s) { draft.title = s } }
                    }
                }
                Section {
                    DatePicker("Due", selection: $draft.due, displayedComponents: .date)
                    Toggle("Repeats every year", isOn: $draft.yearly)
                }
                Section("Note") {
                    TextField("Where to do it, what you need", text: $draft.note, axis: .vertical).lineLimit(2...5)
                }
                if let problem { Section { Text(problem).font(.footnote).foregroundStyle(Theme.action) } }
                if deadlines.items.contains(where: { $0.id == draft.id }) {
                    Section {
                        Button(draft.yearly ? "Done this year" : "Done") { deadlines.markDone(draft); dismiss() }
                        Button("Delete", role: .destructive) { deadlines.delete(draft); dismiss() }
                    }
                }
            }
            .navigationTitle("Deadline")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        problem = deadlines.save(draft)
                        if problem == nil { dismiss() }
                    }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
}
