import SwiftUI

struct GiftIdeasView: View {
    let personID: Int
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var occasion = ""
    @State private var ideas: [GiftIdea] = []
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What are you celebrating?", text: $occasion)
                        .onChange(of: occasion) { ideas = []; error = nil }
                    Button(ideas.isEmpty ? "Find gift ideas" : "Find fresh ideas") {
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
        do {
            ideas = try await NetworkManager.shared.fetchGiftIdeas(
                personID: personID,
                occasion: occasion.trimmingCharacters(in: .whitespacesAndNewlines),
                refresh: true
            )
        } catch {
            self.error = error.localizedDescription
        }
    }
}
