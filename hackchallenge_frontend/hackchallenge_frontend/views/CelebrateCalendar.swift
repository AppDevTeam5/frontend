import SwiftUI

struct CelebrateCalendar: View {
    @Binding var selectedDate: Date
    let reload: Int
    @State private var loadedMonth: Date?
    @State private var dates: [String: [UpcomingDate]] = [:]
    @State private var error: String?
    @State private var retry = 0

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        return calendar
    }()
    private let columns = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 4), count: 7)

    private var month: Date { calendar.dateInterval(of: .month, for: selectedDate)?.start ?? selectedDate }
    private var daysInMonth: Int { calendar.range(of: .day, in: .month, for: month)?.count ?? 1 }
    private var leadingDays: Int {
        (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
    }
    private var selectedOccasions: [UpcomingDate] { occasions(on: selectedDate) }

    var body: some View {
        Group {
            Section {
                VStack(spacing: 12) {
                    monthHeader
                    LazyVGrid(columns: columns, spacing: 5) {
                        ForEach(0..<7) { offset in
                            Text(calendar.veryShortStandaloneWeekdaySymbols[(calendar.firstWeekday - 1 + offset) % 7])
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                        ForEach(7..<(7 + leadingDays + daysInMonth), id: \.self) { slot in
                            let offset = slot - 7 - leadingDays
                            if offset < 0 {
                                Color.clear.frame(height: 44).accessibilityHidden(true)
                            } else if let day = calendar.date(byAdding: .day, value: offset, to: month) {
                                dayButton(day)
                            }
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            Section(selectedDate.formatted(.dateTime.weekday(.wide).month(.wide).day())) {
                if let error {
                    Text(error).foregroundStyle(.secondary)
                    Button("Try again") { retry += 1 }
                } else if loadedMonth != month {
                    ProgressView("Loading dates…")
                } else if selectedOccasions.isEmpty {
                    Text("No occasions on this date.").foregroundStyle(.secondary)
                } else {
                    ForEach(selectedOccasions.indices, id: \.self) { index in
                        OccasionGiftLink(occasion: selectedOccasions[index])
                    }
                }
            }
        }
        .task(id: LoadRequest(month: month, reload: reload, retry: retry)) { await loadMonth() }
    }

    private var monthHeader: some View {
        HStack {
            Text(month.formatted(.dateTime.month(.wide).year()))
                .font(EvanescentStyle.font(22, .bold, relativeTo: .title2))
                .foregroundStyle(EvanescentStyle.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Today") { selectedDate = .now }
                .font(.subheadline.weight(.semibold))
            Button("Previous month", systemImage: "chevron.left") { stepMonth(-1) }
                .labelStyle(.iconOnly)
            Button("Next month", systemImage: "chevron.right") { stepMonth(1) }
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
    }

    private func dayButton(_ day: Date) -> some View {
        let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(day)
        let entries = occasions(on: day)
        let dayText = isSelected ? EvanescentStyle.calendarSelectionText : (isToday ? Color.accentColor : .primary)
        return Button {
            selectedDate = day
        } label: {
            VStack(spacing: 4) {
                Text(day, format: .dateTime.day())
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(dayText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 3) {
                    ForEach(entries.indices.prefix(3), id: \.self) { index in
                        Circle().fill(OccasionMark.style(for: entries[index].kind).tint)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                isSelected ? EvanescentStyle.calendarSelection : .clear,
                in: RoundedRectangle(cornerRadius: 10)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
        .accessibilityValue(entries.map(\.name).joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func occasions(on day: Date) -> [UpcomingDate] {
        guard loadedMonth == month else { return [] }
        return dates[OccasionDate.key(for: day)] ?? []
    }

    private func stepMonth(_ step: Int) {
        if let next = calendar.date(byAdding: .month, value: step, to: month) {
            selectedDate = next
        }
    }

    private func loadMonth() async {
        let requestedMonth = month
        error = nil
        do {
            let entries = try await NetworkManager.shared.upcomingDates(
                start: OccasionDate.key(for: requestedMonth), days: daysInMonth - 1
            )
            try Task.checkCancellation()
            dates = Dictionary(grouping: entries, by: \.date)
            loadedMonth = requestedMonth
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private struct LoadRequest: Equatable {
        let month: Date
        let reload: Int
        let retry: Int
    }
}

struct OccasionGiftLink: View {
    let occasion: UpcomingDate

    var body: some View {
        NavigationLink {
            OccasionDestination(occasion: occasion)
        } label: {
            HStack(spacing: 12) {
                OccasionMark(kind: occasion.kind)
                VStack(alignment: .leading, spacing: 3) {
                    Text(occasion.name).font(.headline)
                    Text(occasion.displayDate).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct OccasionDestination: View {
    let occasion: UpcomingDate

    var body: some View {
        if let eventID = occasion.eventID {
            EventDetailView(eventID: eventID)
        } else if occasion.kind == "birthday", let personID = occasion.personID {
            GiftPlanView(personID: personID)
        } else {
            GiftRecipientView(occasion: occasion)
        }
    }
}

struct GiftRecipientView: View {
    let occasion: UpcomingDate
    @State private var friends: [FriendsModel.Friend]?
    @State private var recipient: FriendsModel.Friend?
    @State private var error: String?
    @State private var retry = 0

    var body: some View {
        List {
            Section(occasion.name) {
                if let error {
                    Text(error)
                    Button("Try again") { retry += 1 }
                } else if let friends {
                    if friends.isEmpty {
                        Text("Connect with a friend in the Friends tab to find gift ideas for them.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(friends) { friend in
                        Button(friend.name, systemImage: "person.crop.circle") { recipient = friend }
                    }
                } else {
                    ProgressView("Loading friends…")
                }
            }
        }
        .navigationTitle("Who’s it for?")
        .toolbarVisibility(.visible, for: .navigationBar)
        .sheet(item: $recipient) { friend in
            if let personID = friend.personID {
                GiftIdeasView(personID: personID, name: friend.name,
                              occasion: occasion.kind == "birthday" ? "Birthday" : occasion.name)
            }
        }
        .task(id: retry) {
            error = nil
            do {
                let list = try await NetworkManager.shared.fetchFriends()
                try Task.checkCancellation()
                friends = list.friends.filter { $0.personID != nil }.sorted { first, second in
                    if let birthday = occasion.personID,
                       (first.personID == birthday) != (second.personID == birthday) {
                        return first.personID == birthday
                    }
                    return first.name.localizedStandardCompare(second.name) == .orderedAscending
                }
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
}
