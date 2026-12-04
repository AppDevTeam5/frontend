import SwiftUI

struct WishlistsView: View {
    @State private var items: [WishlistModel.Item]?
    @State private var adding = false
    @State private var pendingDelete: WishlistModel.Item?
    @State private var deleting = false
    @State private var error: String?
    private let api = NetworkManager.shared

    var body: some View {
        List {
            if let error {
                Section {
                    Text(error)
                    Button("Try again") { Task { await load() } }
                }
            }
            if let items {
                if items.isEmpty {
                    ContentUnavailableView("Your wishlist is empty", systemImage: "gift",
                                           description: Text("Add something you’d be happy to receive."))
                }
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.name).font(.headline)
                        if let note = item.note, !note.isEmpty {
                            Text(note).foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions {
                        Button("Remove", role: .destructive) { pendingDelete = item }
                            .disabled(deleting)
                    }
                }
            } else if error == nil {
                ProgressView("Loading your wishlist…")
            }
        }
        .navigationTitle("My wishlist")
        .toolbar {
            Button("Add a wish", systemImage: "plus") { adding = true }.disabled(deleting)
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            AddWishView { item in
                if items == nil { items = [] }
                items?.append(item)
                adding = false
            }
        }
        .confirmationDialog("Remove this wish?", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible, presenting: pendingDelete) { item in
            Button("Remove \(item.name)", role: .destructive) { Task { await remove(item) } }
        }
    }

    private func load() async {
        error = nil
        do {
            let wishlist = try await api.fetchWishlist()
            try Task.checkCancellation()
            items = wishlist.items
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func remove(_ item: WishlistModel.Item) async {
        guard !deleting else { return }
        deleting = true
        defer { deleting = false }
        do {
            try await api.removeWish(id: item.id)
            items?.removeAll { $0.id == item.id }
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct AddWishView: View {
    let onAdd: (WishlistModel.Item) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var note = ""
    @State private var saving = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Wish", text: $name)
                TextField("Details (optional)", text: $note, axis: .vertical)
                if let message { Text(message) }
            }
            .disabled(saving)
            .navigationTitle("Add a wish")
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
        message = nil
        do {
            let item = try await NetworkManager.shared.addWish(
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                note: note.trimmingCharacters(in: .whitespacesAndNewlines)
            )
            onAdd(item)
        } catch {
            message = error.localizedDescription
        }
    }
}
