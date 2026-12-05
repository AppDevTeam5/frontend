import SwiftUI

struct FriendProfileView: View {
    let friend: FriendsModel.Friend
    @State private var wishlist: WishlistModel?
    @State private var message: String?
    @State private var changingClaim = false
    @State private var showingIdeas = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Circle().fill(Color(.systemGray5))
                        .overlay { Circle().strokeBorder() }
                        .frame(width: 72, height: 72)
                    VStack(alignment: .leading) {
                        Text(friend.name).font(.title2.bold())
                        Text(occasionSummary).font(.subheadline).foregroundStyle(.secondary)
                    }
                }

                if let personID = friend.personID {
                    ViewThatFits(in: .horizontal) {
                        HStack { planningButtons(personID: personID) }
                        VStack(alignment: .leading) { planningButtons(personID: personID) }
                    }
                }

                if let message {
                    Text(message)
                    Button("Reload wishlist") { Task { await loadWishlist() } }
                }
                if let wishlist {
                    ForEach(wishlist.items) { item in wishlistRow(item) }
                    if wishlist.items.isEmpty {
                        Text("No wishlist items yet.").foregroundStyle(.secondary)
                    } else {
                        Text("Reservations are hidden from the wishlist owner.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else if message == nil {
                    ProgressView()
                }
            }
            .padding(20)
        }
        .task(id: friend.id) { await loadWishlist() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .sheet(isPresented: $showingIdeas) {
            if let personID = friend.personID {
                GiftIdeasView(personID: personID, name: friend.name)
            }
        }
    }

    @ViewBuilder
    private func planningButtons(personID: Int) -> some View {
        Button("Get gift ideas", systemImage: "sparkles") { showingIdeas = true }
            .buttonStyle(.borderedProminent)
        NavigationLink {
            GiftPlanView(personID: personID)
        } label: {
            Label("Gift plan", systemImage: "gift")
        }
        .buttonStyle(.bordered)
    }

    private func loadWishlist() async {
        message = nil
        do {
            wishlist = try await NetworkManager.shared.fetchWishlist(for: friend.id)
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    private func toggleClaim(_ item: WishlistModel.Item) async {
        guard !changingClaim else { return }
        changingClaim = true
        defer { changingClaim = false }
        message = nil
        do {
            let updated = try await NetworkManager.shared.setClaim(for: item.id, reserved: item.claim == nil)
            if let index = wishlist?.items.firstIndex(where: { $0.id == item.id }) {
                wishlist?.items[index] = updated
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private var occasionSummary: String {
        let days = friend.daysUntilOccasion
        let date = friend.occasionDate?.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        let when = days == 0 ? "today" : days == 1 ? "tomorrow" : "in \(days) days"
        return [friend.occasion, date, when].compactMap { $0 }.joined(separator: " · ")
    }

    private func wishlistRow(_ item: WishlistModel.Item) -> some View {
        HStack(alignment: .top, spacing: 10) {
            GiftPhoto(source: item.imageURL, size: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).font(.headline)
                let price = item.price.map { "$\($0)" }
                let source = item.url.flatMap { URL(string: $0)?.host }
                Text([price, source].compactMap { $0 }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
                if let detail = item.note {
                    Text(detail)
                }
            }
            Spacer(minLength: 0)
            if item.claim == "by_someone" {
                Text("Reserved").foregroundStyle(.secondary)
            } else {
                Button(item.claim == "by_you" ? "Release" : "Reserve") {
                    Task { await toggleClaim(item) }
                }
                .buttonStyle(.bordered)
                .disabled(changingClaim)
            }
        }
        .font(.footnote)
        .padding(12)
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder() }
    }
}
