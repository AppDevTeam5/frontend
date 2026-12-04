import SwiftUI

struct HomeView: View {
    @State private var events: [EventsModel]?
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(Date.now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                            .foregroundStyle(.secondary)
                        Text("Hi, \(NetworkManager.shared.userName.split(separator: " ").first ?? "")")
                            .font(.title.bold())
                    }
                    Spacer()
                    Image(systemName: "person.crop.square").font(.title2)
                        .padding(12).overlay { RoundedRectangle(cornerRadius: 10).strokeBorder() }
                }
                HStack {
                    Text("COMING UP").font(.subheadline.bold())
                    Spacer()
                    Text("Next 30 days").font(.subheadline)
                }
                .foregroundStyle(.secondary)

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.secondary)
                    Button("Retry") { Task { await loadEvents() } }
                } else if let events {
                    if events.isEmpty {
                        Text("Nothing coming up in the next 30 days.").foregroundStyle(.secondary)
                    }
                    ForEach(events) { event in
                        eventCard(event, featured: event.id == events.first?.id)
                    }
                } else {
                    ProgressView()
                }
            }
            .padding(20)
        }
        .task { await loadEvents() }
        .refreshable { await loadEvents() }
        .safeAreaInset(edge: .bottom, alignment: .trailing) {
            Label("Get ideas", systemImage: "sparkles")
                .font(.subheadline.bold()).padding()
                .foregroundStyle(Color(.systemBackground))
                .background(Color.primary, in: Capsule())
                .padding(.trailing, 16).padding(.bottom, 8)
        }
    }

    private func loadEvents() async {
        errorMessage = nil
        do {
            events = try await NetworkManager.shared.fetchUpcoming()
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    private func eventCard(_ event: EventsModel, featured: Bool) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Circle().fill(Color(.systemGray5))
                    .overlay { Circle().strokeBorder() }
                    .frame(width: featured ? 48 : 42, height: featured ? 48 : 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.name).font(.headline)
                    let when = event.days_left == 0 ? "Today" : event.days_left == 1 ? "Tomorrow" : "in \(event.days_left) days"
                    Text(featured ? "\(when) · \(event.formattedDate)" : when)
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)

            }
            if featured {
                HStack {
                    ForEach(["Wishlist", "Get ideas", "Plan"], id: \.self) { title in
                        Text(title).font(.subheadline.bold())
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .foregroundStyle(title == "Get ideas" ? Color(.systemBackground) : .primary)
                            .background { if title == "Get ideas" { RoundedRectangle(cornerRadius: 9).fill(.primary) } }
                            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder() }
                    }
                }
            }
        }
        .padding(featured ? 16 : 12)
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(lineWidth: featured ? 2 : 1) }
    }
}
