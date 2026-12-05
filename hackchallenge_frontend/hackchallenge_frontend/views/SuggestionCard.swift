import SwiftUI

struct SuggestionCard: View {
    let idea: GiftIdea
    let canPlanGift: Bool
    let onChange: (GiftIdea) -> Void

    @State private var working = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(idea.title)
                    .font(canPlanGift ? .headline : EvanescentStyle.font(19, .bold, relativeTo: .headline))
                Spacer(minLength: 8)
                Menu {
                    if idea.status != "saved" {
                        Button("Save idea", systemImage: "bookmark") { Task { await setStatus(.saved) } }
                    }
                    if canPlanGift && idea.plannedGiftID == nil {
                        Button("Plan this gift", systemImage: "gift") { Task { await plan() } }
                    }
                    Button("Dismiss idea", systemImage: "xmark", role: .destructive) {
                        Task { await setStatus(.dismissed) }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .disabled(working)
                .accessibilityLabel("Actions for \(idea.title)")
            }
            if idea.status == "saved" {
                Label("Saved", systemImage: "bookmark.fill").font(.caption)
            }
            if idea.plannedGiftID != nil {
                Label("In your gift plan", systemImage: "gift.fill").font(.caption)
            }
            if idea.fromWishlist == true {
                Label("From their wishlist", systemImage: "heart.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
            if let price = idea.price {
                Text("Estimated \(price.formatted(.currency(code: "USD")))")
                    .foregroundStyle(Color.accentColor)
            }
            Text(idea.reason).foregroundStyle(.secondary)
            if working { ProgressView() }
            if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 4)
    }

    private func setStatus(_ status: SuggestionStatus) async {
        await update {
            var revised = try await NetworkManager.shared.setIdeaStatus(id: idea.id, status: status)
            revised.fromWishlist = idea.fromWishlist
            revised.plannedGiftID = revised.plannedGiftID ?? idea.plannedGiftID
            return revised
        }
    }

    private func plan() async {
        await update {
            let gift = try await NetworkManager.shared.planGift(ideaID: idea.id)
            var revised = idea
            revised.plannedGiftID = gift.id
            return revised
        }
    }

    private func update(_ operation: () async throws -> GiftIdea) async {
        guard !working else { return }
        working = true
        message = nil
        defer { working = false }
        do {
            onChange(try await operation())
        } catch {
            message = error.localizedDescription
        }
    }
}
