import SwiftUI

struct ContactsView: View {
    @State private var contacts: [Contact]?
    @State private var adding = false
    @State private var error: String?
    @State private var reload = 0

    var body: some View {
        List {
            if let contacts {
                ForEach(contacts) { contact in
                    NavigationLink {
                        GiftPlanView(personID: contact.id) { reload += 1 }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(contact.name).font(.headline)
                            if let relationship = contact.relationship, !relationship.isEmpty {
                                Text(relationship).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if contacts.isEmpty {
                    ContentUnavailableView("No manual contacts", systemImage: "person.crop.circle",
                                           description: Text("Add someone who doesn’t use Evanescent."))
                }
            } else if error == nil {
                ProgressView("Loading contacts…")
            }
            if let error {
                Text(error)
                Button("Try again") { reload += 1 }
            }
        }
        .navigationTitle("Contacts")
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbar {
            Button("Add contact", systemImage: "plus") { adding = true }
        }
        .task(id: reload) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding, onDismiss: { reload += 1 }) {
            ContactEditor()
        }
    }

    private func load() async {
        error = nil
        do {
            let result = try await NetworkManager.shared.contacts()
            try Task.checkCancellation()
            contacts = result.filter { $0.linkedUserID == nil }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}

struct ContactEditor: View {
    let contact: Contact?
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var relationship: String
    @State private var hobbies: String
    @State private var notes: String
    @State private var month: Int?
    @State private var day: Int?
    @State private var working = false
    @State private var confirmingDelete = false
    @State private var error: String?

    private let calendar = Calendar(identifier: .gregorian)

    init(contact: Contact? = nil, onDelete: @escaping () -> Void = {}) {
        self.contact = contact
        self.onDelete = onDelete
        _name = State(initialValue: contact?.name ?? "")
        _relationship = State(initialValue: contact?.relationship ?? "")
        _hobbies = State(initialValue: contact?.hobbies ?? "")
        _notes = State(initialValue: contact?.additionalInfo ?? "")
        _month = State(initialValue: contact?.birthMonth)
        _day = State(initialValue: contact?.birthDay)
    }

    private var daysInMonth: Int {
        guard let month,
              let date = calendar.date(from: DateComponents(year: contact?.birthYear ?? 2000, month: month)),
              let days = calendar.range(of: .day, in: .month, for: date) else { return 0 }
        return days.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name).textContentType(.name)
                    Picker("Birth month", selection: $month) {
                        Text("Choose month").tag(nil as Int?)
                        ForEach(Array(calendar.standaloneMonthSymbols.enumerated()), id: \.offset) { index, title in
                            Text(title).tag(index + 1)
                        }
                    }
                    .onChange(of: month) { if let day, day > daysInMonth { self.day = nil } }
                    Picker("Birth day", selection: $day) {
                        Text("Choose day").tag(nil as Int?)
                        ForEach(0..<daysInMonth, id: \.self) { index in
                            Text((index + 1).formatted()).tag(index + 1)
                        }
                    }
                    .disabled(month == nil)
                }
                Section("Gift hints") {
                    TextField("Relationship (optional)", text: $relationship)
                    TextField("Interests (optional)", text: $hobbies, axis: .vertical)
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                }
                if let error { Text(error) }
                if contact != nil {
                    Button("Delete contact", role: .destructive) { confirmingDelete = true }
                }
            }
            .disabled(working)
            .navigationTitle(contact == nil ? "Add contact" : "Edit contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(working)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(working || !canSave)
                }
            }
            .confirmationDialog("Delete this contact and their gift plan?", isPresented: $confirmingDelete,
                                titleVisibility: .visible) {
                Button("Delete contact", role: .destructive) { Task { await remove() } }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (day.map { $0 > 0 && $0 <= daysInMonth } ?? false)
    }

    private func save() async {
        guard canSave, let month, let day else { return }
        let input = ContactInput(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            birth_month: month, birth_day: day,
            hobbies: hobbies.trimmingCharacters(in: .whitespacesAndNewlines),
            additional_info: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            relationship: relationship.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        await perform { _ = try await NetworkManager.shared.saveContact(input, id: contact?.id) }
    }

    private func remove() async {
        guard let contact else { return }
        await perform {
            try await NetworkManager.shared.deleteContact(id: contact.id)
            onDelete()
        }
    }

    private func perform(_ operation: () async throws -> Void) async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        do {
            try await operation()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
