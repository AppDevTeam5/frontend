import SwiftUI

struct GiftIdeasView: View {
    let personID: Int
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var occasion = ""
    @State private var ideas: [GiftIdea] = []
    @State private var loading = false
    @State private var error: String?
    @State private var notice: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What are you celebrating?", text: $occasion)
                        .onChange(of: occasion) { ideas = []; error = nil; notice = nil }
                    Button(ideas.isEmpty ? "Find gift ideas" : "Show more ideas") {
                        Task { await generate() }
                    }
                } header: {
                    Text("Ideas for \(name)")
                } footer: {
                    Text("The occasion is optional. This uses the friend card, wishlist, and remaining gift budget for suggestions.")
                }
                .disabled(loading)
                if loading {
                    ProgressView("Finding ideas…")
                }
                if let error { Text(error).foregroundStyle(.secondary) }
                if let notice { Text(notice).foregroundStyle(.secondary) }
                if !ideas.isEmpty {
                    Section("Gift ideas") {
                        ForEach(ideas) { idea in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(idea.title).font(.headline)
                                if let price = idea.price {
                                    Text(price, format: .currency(code: "USD"))
                                        .foregroundStyle(Color.accentColor)
                                }
                                Text(idea.reason).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Gift ideas")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func generate() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        error = nil
        notice = nil
        do {
            let batch = try await NetworkManager.shared.fetchGiftIdeas(
                personID: personID,
                occasion: occasion.trimmingCharacters(in: .whitespacesAndNewlines),
                refresh: !ideas.isEmpty
            )
            var seen = Set(ideas.map { normalizedTitle($0.title) })
            let added = batch.filter { seen.insert(normalizedTitle($0.title)).inserted }
            ideas.append(contentsOf: added)
            if added.isEmpty { notice = "No new ideas came back. Try again or add an occasion." }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func normalizedTitle(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}
