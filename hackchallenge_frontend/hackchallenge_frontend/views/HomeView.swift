import SwiftUI

struct HomeView: View {
    @State private var dates: [UpcomingDate]?
    @State private var message: String?
    private let api = NetworkManager.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Evanescent")
                        .font(.system(.largeTitle, design: .serif).weight(.bold))
                    if let firstName = api.userName.split(separator: " ").first {
                        Text("Hi, \(firstName)")
                            .font(.headline)
                    }
                    Text("Find a gift that feels like them.")
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        OccasionMark(kind: dates?.first?.kind)
                        Text("Coming up next")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    if let date = dates?.first {
                        Text(date.name).font(.title2.bold())
                        Text(date.displayDate).foregroundStyle(.secondary)
                    } else if let message {
                        Text(message).foregroundStyle(.secondary)
                        Button("Try again") { Task { await load() } }
                    } else if dates != nil {
                        Text("No dates in the next 30 days.").font(.headline)
                        Text("Add a birthday, a tradition, or another day you want to remember.")
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView("Loading dates…")
                    }
                    NavigationLink("Open Celebrate") { CelebrateView() }
                        .buttonStyle(.borderedProminent)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background {
                    RoundedRectangle(cornerRadius: 22)
                        .fill(.background)
                        .overlay {
                            RoundedRectangle(cornerRadius: 22)
                                .fill(LinearGradient(
                                    colors: [Color.accentColor.opacity(0.15), Color.orange.opacity(0.10)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                        }
                }

                if let dates, dates.count > 1 {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Later in the next 30 days")
                            .font(.headline)
                        ForEach(dates.indices.dropFirst(), id: \.self) { index in
                            let date = dates[index]
                            HStack(spacing: 12) {
                                OccasionMark(kind: date.kind)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(date.name).font(.headline)
                                    Text(date.displayDate)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: 560)
            .padding(22)
            .frame(maxWidth: .infinity)
        }
        .background(Color.accentColor.opacity(0.08).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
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
