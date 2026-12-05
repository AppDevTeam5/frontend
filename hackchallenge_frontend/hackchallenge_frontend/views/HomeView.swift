import SwiftUI

struct HomeView: View {
    private enum Display: String, CaseIterable {
        case blocks = "Blocks"
        case list = "List"
    }

    private enum OccasionFilter: String, CaseIterable {
        case all = "All days"
        case birthdays = "Birthdays"
        case special = "Special days"
        case holidays = "Holidays"
        case events = "Events"

        func includes(_ occasion: UpcomingDate) -> Bool {
            switch self {
            case .all: true
            case .birthdays: occasion.kind == "birthday"
            case .special: occasion.kind == "special_day"
            case .holidays: occasion.kind == "festival"
            case .events: occasion.kind == "event"
            }
        }
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var dates: [UpcomingDate]?
    @State private var message: String?
    @State private var display = Display.blocks
    @State private var filter = OccasionFilter.all
    @State private var adding = false
    @State private var reload = 0
    private let api = NetworkManager.shared
    private let smallPhotos = [
        "HomeLaterOne", "HomeLaterTwo", "HomeLaterThree",
        "HomeLaterFour", "HomeLaterFive", "HomeLaterSix"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                EvanescentHeader(title: "Evanescent", actionLabel: "Add special date") {
                    adding = true
                }
                toolbar
                if let dates {
                    let visibleDates = dates.filter(filter.includes)
                    if visibleDates.isEmpty {
                        emptyState(filtered: filter != .all)
                    } else if display == .list || dynamicTypeSize.isAccessibilitySize {
                        ForEach(visibleDates.indices, id: \.self) { index in
                            occasionLink(visibleDates[index]) {
                                listCard(visibleDates[index])
                            }
                        }
                    } else {
                        blocks(visibleDates)
                    }
                } else if message == nil {
                    ProgressView("Loading dates…")
                        .padding(.vertical, 20)
                }
                if let message {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(message).foregroundStyle(EvanescentStyle.muted)
                        Button("Try again") { reload += 1 }
                    }
                    .padding(.vertical, 12)
                }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
        }
        .background(EvanescentStyle.background.ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
        .task(id: reload) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            AddSpecialDayView(date: .now) { _ in
                adding = false
                reload += 1
            }
        }
    }

    @ViewBuilder
    private var toolbar: some View {
        if dynamicTypeSize.isAccessibilitySize {
            occasionMenu
        } else {
            ViewThatFits(in: .horizontal) {
                HStack {
                    displayPicker
                    Spacer()
                    occasionMenu
                }
                VStack(alignment: .leading, spacing: 8) {
                    displayPicker
                    occasionMenu
                }
            }
        }
    }

    private var displayPicker: some View {
        HStack(spacing: 0) {
            ForEach(Display.allCases, id: \.self) { option in
                Button {
                    display = option
                } label: {
                    Text(option.rawValue)
                        .font(EvanescentStyle.font(13, display == option ? .bold : .semibold, relativeTo: .subheadline))
                        .foregroundStyle(display == option ? EvanescentStyle.ink : EvanescentStyle.muted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(display == option ? EvanescentStyle.paper : Color.clear, in: Capsule())
                        .frame(minHeight: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(display == option ? .isSelected : [])
            }
        }
        .padding(.horizontal, 3)
        .background(EvanescentStyle.control, in: Capsule())
    }

    private var occasionMenu: some View {
        Menu {
            Picker("Filter days", selection: $filter) {
                ForEach(OccasionFilter.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(filter.rawValue)
                    .font(EvanescentStyle.font(13, .semibold, relativeTo: .subheadline))
                Image(systemName: "chevron.down").font(.caption2)
            }
            .foregroundStyle(EvanescentStyle.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(EvanescentStyle.paper, in: Capsule())
            .overlay { Capsule().strokeBorder(EvanescentStyle.border) }
        }
        .accessibilityLabel("Filter days")
        .accessibilityValue(filter.rawValue)
    }

    private func blocks(_ dates: [UpcomingDate]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let first = dates.first {
                occasionLink(first) { heroCard(first) }
            }
            if dates.count > 1 {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                    ForEach(dates.indices.dropFirst().prefix(2), id: \.self) { index in
                        occasionLink(dates[index]) { mediumCard(dates[index], index: index) }
                    }
                }
            }
            if dates.count > 3 {
                Text("Other")
                    .font(EvanescentStyle.font(15, .bold, relativeTo: .headline))
                    .foregroundStyle(EvanescentStyle.ink)
                    .accessibilityAddTraits(.isHeader)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 10) {
                    ForEach(dates.indices.dropFirst(3), id: \.self) { index in
                        occasionLink(dates[index]) {
                            smallCard(dates[index], photoName: smallPhotos[(index - 3) % smallPhotos.count])
                        }
                    }
                }
            }
        }
    }

    private func heroCard(_ date: UpcomingDate) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(date.name)
                .font(EvanescentStyle.font(21, .bold, relativeTo: .title2))
                .lineLimit(2)
            Spacer(minLength: 12)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(date.daysUntil)").font(EvanescentStyle.font(53, .extraBold, relativeTo: .largeTitle))
                Text(dayLabel(date.daysUntil)).font(EvanescentStyle.font(16, .semibold))
            }
            Text(date.shortDisplayDate)
                .font(EvanescentStyle.font(13, relativeTo: .subheadline))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 160, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background { photo("HomeHero", shade: 0.43) }
        .clipShape(.rect(cornerRadius: 20))
        .foregroundStyle(.white)
    }

    private func mediumCard(_ date: UpcomingDate, index: Int) -> some View {
        VStack(spacing: 0) {
            Text(date.name)
                .font(EvanescentStyle.font(14, .bold, relativeTo: .subheadline))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(7)
                .frame(maxWidth: .infinity, minHeight: 35)
                .background(index == 1 ? Color(red: 0.91, green: 0.62, blue: 0.39) :
                    Color(red: 0.65, green: 0.72, blue: 0.91))
                .foregroundStyle(Color(red: 0.11, green: 0.1, blue: 0.17))
            VStack(spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(date.daysUntil)").font(EvanescentStyle.font(42, .extraBold, relativeTo: .largeTitle))
                    Text(dayLabel(date.daysUntil)).font(EvanescentStyle.font(12, .semibold, relativeTo: .caption))
                }
                Text(date.shortDisplayDate)
                    .font(EvanescentStyle.font(12, relativeTo: .caption))
                    .multilineTextAlignment(.center)
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 136)
            .background { photo("HomeOccasion", shade: 0.48, zoom: 1.4) }
            .foregroundStyle(.white)
        }
        .clipShape(.rect(cornerRadius: 20))
    }

    private func smallCard(_ date: UpcomingDate, photoName: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(date.name)
                .font(EvanescentStyle.font(12, .bold, relativeTo: .caption))
                .lineLimit(2)
            Spacer(minLength: 5)
            Text("\(date.daysUntil)")
                .font(EvanescentStyle.font(25, .extraBold, relativeTo: .title2))
            Text(dayLabel(date.daysUntil))
                .font(EvanescentStyle.font(11, .semibold, relativeTo: .caption))
        }
        .padding(9)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background { photo(photoName, shade: 0.51) }
        .clipShape(.rect(cornerRadius: 16))
        .foregroundStyle(.white)
    }

    private func listCard(_ date: UpcomingDate) -> some View {
        HStack(spacing: 12) {
            OccasionMark(kind: date.kind)
            VStack(alignment: .leading, spacing: 3) {
                Text(date.name).font(EvanescentStyle.font(18, .bold, relativeTo: .headline))
                Text(date.shortDisplayDate)
                    .font(EvanescentStyle.font(14))
                    .foregroundStyle(EvanescentStyle.muted)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").foregroundStyle(EvanescentStyle.muted)
        }
        .padding(14)
        .background(EvanescentStyle.paper, in: .rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(EvanescentStyle.border) }
        .foregroundStyle(EvanescentStyle.ink)
    }

    private func emptyState(filtered: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(filtered ? "No matching dates" : "No dates in the next 30 days")
                .font(EvanescentStyle.font(20, .bold, relativeTo: .title3))
                .foregroundStyle(EvanescentStyle.ink)
            if filtered {
                Button("Show all days") { filter = .all }
            } else {
                Text("Add a birthday, a tradition, or another day you want to remember.")
                    .foregroundStyle(EvanescentStyle.muted)
                NavigationLink("Open Celebrate") {
                    CelebrateView(showsBackButton: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(EvanescentStyle.paper, in: .rect(cornerRadius: 20))
    }

    private func occasionLink<Label: View>(_ date: UpcomingDate, @ViewBuilder label: () -> Label) -> some View {
        NavigationLink {
            OccasionDestination(occasion: date)
                .toolbarVisibility(.visible, for: .navigationBar)
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(date.name)
        .accessibilityValue("\(date.shortDisplayDate), \(date.daysUntil) \(dayLabel(date.daysUntil))")
        .accessibilityHint(date.eventID == nil ? "Opens gift planning" : "Opens event details")
    }

    private func dayLabel(_ count: Int) -> String {
        count == 1 ? "day left" : "days left"
    }

    private func photo(_ name: String, shade: Double, zoom: CGFloat = 1) -> some View {
        GeometryReader { geometry in
            Image(name)
                .resizable()
                .scaledToFill()
                .frame(width: geometry.size.width, height: geometry.size.height)
                .scaleEffect(zoom)
                .clipped()
                .overlay(.black.opacity(shade))
        }
        .accessibilityHidden(true)
    }

    private func load() async {
        message = nil
        do {
            let result = try await api.upcomingDates()
            try Task.checkCancellation()
            dates = result
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }
}
