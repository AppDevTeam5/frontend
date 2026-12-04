import SwiftUI

struct CelebrateView: View {
    @State private var upcoming: [UpcomingDate]?
    @State private var personalDays: [SpecialDay] = []
    @State private var addingDay = false
    @State private var reload = 0
    @State private var error: String?
    private let api = NetworkManager.shared

    var body: some View {
        List {
            if let error {
                Text(error)
                Button("Try again") { reload += 1 }
            }
            Section("Next 30 days") {
                if let upcoming {
                    if upcoming.isEmpty { Text("No upcoming dates in the next 30 days.") }
                    ForEach(upcoming.indices, id: \.self) { index in
                        let entry = upcoming[index]
                        LabeledContent(entry.name, value: entry.date)
                    }
                } else if error == nil {
                    ProgressView("Loading dates…")
                }
            }
            Section("My special dates") {
                if personalDays.isEmpty && upcoming != nil {
                    Text("Add a birthday or a tradition to remember.")
                }
                ForEach(personalDays) { day in
                    VStack(alignment: .leading) {
                        Text(day.name)
                        Text(day.recurring ? "\(day.date) · Every year" : day.date)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Celebrate")
        .toolbar {
            Button("Add date", systemImage: "plus") { addingDay = true }
        }
        .sheet(isPresented: $addingDay) {
            AddSpecialDayView { day in
                personalDays.append(day)
                addingDay = false
                reload += 1
            }
        }
        .task(id: reload) {
            error = nil
            do {
                let entries = try await api.upcomingDates()
                let days = try await api.specialDays()
                try Task.checkCancellation()
                upcoming = entries
                personalDays = days.filter { !$0.shared }
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}

private struct AddSpecialDayView: View {
    let onSave: (SpecialDay) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var date = Date()
    @State private var recurring = true
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                DatePicker("Date", selection: $date, displayedComponents: .date)
                Toggle("Repeat every year", isOn: $recurring)
                if let error { Text(error) }
            }
            .disabled(saving)
            .navigationTitle("Add special date")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(saving || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }

    private func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        error = nil
        do {
            let day = try await NetworkManager.shared.addSpecialDay(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines), date: date, recurring: recurring
            )
            onSave(day)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
