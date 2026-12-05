import SwiftUI

struct CelebrateView: View {
    var showsBackButton = false
    @State private var showingCalendar = true
    @State private var selectedDate = Date.now
    @State private var addingDay = false
    @State private var reload = 0

    var body: some View {
        List {
            EvanescentHeader(title: "Celebrate", actionLabel: "Add date") {
                addingDay = true
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 7, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            Picker("View", selection: $showingCalendar) {
                Text("Calendar").tag(true)
                Text("Agenda").tag(false)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)

            NavigationLink {
                EventsView { reload += 1 }
            } label: {
                Label("Events and invitations", systemImage: "envelope")
            }
            if showingCalendar {
                CelebrateCalendar(selectedDate: $selectedDate, reload: reload)
            } else {
                CelebrateAgenda(reload: reload)
            }
        }
        .scrollContentBackground(.hidden)
        .background(EvanescentStyle.background.ignoresSafeArea())
        .navigationTitle(showsBackButton ? "" : "Celebrate")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(showsBackButton ? .visible : .hidden, for: .navigationBar)
        .sheet(isPresented: $addingDay) {
            AddSpecialDayView(date: showingCalendar ? selectedDate : .now) { day in
                if let date = OccasionDate.date(from: day.date) { selectedDate = date }
                addingDay = false
                reload += 1
            }
        }
    }
}

private struct CelebrateAgenda: View {
    let reload: Int
    @State private var upcoming: [UpcomingDate]?
    @State private var personalDays: [SpecialDay] = []
    @State private var sharedHolidays: [SpecialDay] = []
    @State private var retry = 0
    @State private var error: String?
    private let api = NetworkManager.shared

    var body: some View {
        Group {
            if let error {
                Text(error)
                Button("Try again") { retry += 1 }
            }
            Section("Next 30 days") {
                if let upcoming {
                    if upcoming.isEmpty { Text("No upcoming dates in the next 30 days.") }
                    ForEach(upcoming.indices, id: \.self) { index in
                        let entry = upcoming[index]
                        OccasionGiftLink(occasion: entry)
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
                        Text(day.recurring ? "\(day.displayDate) · Every year" : day.displayDate)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Shared holiday calendar") {
                if sharedHolidays.isEmpty && upcoming != nil {
                    Text("Shared holidays will appear here once added to the calendar.")
                        .foregroundStyle(.secondary)
                }
                ForEach(sharedHolidays) { day in
                    HStack(spacing: 12) {
                        OccasionMark(kind: "festival")
                        VStack(alignment: .leading, spacing: 3) {
                            Text(day.name).font(.headline)
                            Text(day.recurring ? "\(day.displayDate) · Every year" : day.displayDate)
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .task(id: [reload, retry]) {
            error = nil
            do {
                let entries = try await api.upcomingDates()
                let days = try await api.specialDays()
                try Task.checkCancellation()
                upcoming = entries
                personalDays = days.filter { !$0.shared }
                sharedHolidays = days.filter(\.isCurrentHoliday)
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}

struct AddSpecialDayView: View {
    let onSave: (SpecialDay) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var date: Date
    @State private var recurring = true
    @State private var saving = false
    @State private var error: String?

    init(date: Date, onSave: @escaping (SpecialDay) -> Void) {
        _date = State(initialValue: date)
        self.onSave = onSave
    }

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
