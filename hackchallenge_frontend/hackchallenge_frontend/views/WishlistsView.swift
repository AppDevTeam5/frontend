import SwiftUI

struct WishlistsView: View {
    @State private var items: [WishlistModel.Item]?
    @State private var adding = false
    @State private var editing: WishlistModel.Item?
    @State private var pendingDelete: WishlistModel.Item?
    @State private var deleting = false
    @State private var error: String?
    private let api = NetworkManager.shared

    var body: some View {
        List {
            EvanescentHeader(title: "My Wishlist", actionLabel: "Add a wish", disabled: deleting) {
                adding = true
            }
            .padding(.top, 12)
            .wishlistRow()

            if let error {
                VStack(alignment: .leading, spacing: 8) {
                    Text(error).foregroundStyle(EvanescentStyle.muted)
                    Button("Try again") { Task { await load() } }
                }
                .wishlistRow()
            }
            if let items {
                if items.isEmpty {
                    ContentUnavailableView("Your wishlist is empty", systemImage: "gift",
                                           description: Text("Add something you’d be happy to receive."))
                        .foregroundStyle(EvanescentStyle.ink)
                        .wishlistRow()
                }
                ForEach(items) { item in
                    WishCard(item: item)
                        .wishlistRow()
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button("Edit", systemImage: "pencil") { editing = item }
                                .disabled(deleting)
                        }
                        .accessibilityAction(named: Text("Edit wish")) { editing = item }
                        .swipeActions {
                            Button("Remove", role: .destructive) { pendingDelete = item }
                                .disabled(deleting)
                        }
                }
            } else if error == nil {
                ProgressView("Loading your wishlist…")
                    .wishlistRow()
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(EvanescentStyle.background.ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $adding) {
            AddWishView { item in
                if items == nil { items = [] }
                items?.insert(item, at: 0)
                adding = false
            }
            .presentationDragIndicator(.visible)
        }
        .sheet(item: $editing) { wish in
            AddWishView(item: wish) { saved in
                if let index = items?.firstIndex(where: { $0.id == saved.id }) {
                    items?[index] = saved
                }
                editing = nil
            }
            .presentationDragIndicator(.visible)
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

private struct WishCard: View {
    let item: WishlistModel.Item

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                thumbnail
                details
            }
            VStack(alignment: .leading, spacing: 12) {
                thumbnail
                details
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 115, alignment: .leading)
        .background(EvanescentStyle.paper, in: .rect(cornerRadius: 22))
        .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(EvanescentStyle.border) }
    }

    private var thumbnail: some View {
        GiftPhoto(source: item.imageURL, size: 76)
    }

    private var details: some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 5) {
                Text(item.name)
                    .font(EvanescentStyle.font(18, .bold, relativeTo: .headline))
                    .foregroundStyle(EvanescentStyle.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if item.price != nil || item.productURL != nil {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) { metadata }
                        VStack(alignment: .leading, spacing: 4) { metadata }
                    }
                    .font(EvanescentStyle.font(13, relativeTo: .subheadline))
                    .foregroundStyle(EvanescentStyle.muted)
                }
                if let note = item.note, !note.isEmpty {
                    Text(note)
                        .font(EvanescentStyle.font(14, relativeTo: .subheadline))
                        .foregroundStyle(EvanescentStyle.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let url = item.productURL {
                Link(destination: url) {
                    Image("DesignExternalLink")
                        .renderingMode(.template)
                        .foregroundStyle(EvanescentStyle.muted)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open product link for \(item.name)")
            }
        }
    }

    @ViewBuilder
    private var metadata: some View {
        if let price = item.price {
            Text(price, format: .currency(code: "USD"))
        }
        if let url = item.productURL {
            HStack(spacing: 5) {
                Image("DesignRetailerLink").renderingMode(.template)
                    .accessibilityHidden(true)
                Text((url.host ?? "").replacingOccurrences(of: #"^www\."#, with: "", options: .regularExpression))
            }
        }
    }
}

private struct AddWishView: View {
    let item: WishlistModel.Item?
    let onAdd: (WishlistModel.Item) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var note: String
    @State private var link: String
    @State private var photo: String
    @State private var priceText: String
    @State private var saving = false
    @State private var message: String?

    init(item: WishlistModel.Item? = nil, onAdd: @escaping (WishlistModel.Item) -> Void) {
        self.item = item
        self.onAdd = onAdd
        _name = State(initialValue: item?.name ?? "")
        _note = State(initialValue: item?.note ?? "")
        _link = State(initialValue: item?.url ?? "")
        _photo = State(initialValue: item?.imageURL ?? "")
        _priceText = State(initialValue: item?.price?.formatted(.number.grouping(.never)) ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text(item == nil ? "Make a Wish" : "Edit Wish")
                        .font(EvanescentStyle.font(27, .bold, relativeTo: .title))
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 10)
                    Button {
                        dismiss()
                    } label: {
                        Image("DesignClose")
                            .renderingMode(.template)
                            .frame(width: 44, height: 44)
                            .background(EvanescentStyle.blush, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                field("Product link (optional)", icon: "DesignProductLink") {
                    TextField("Product link, optional", text: $link, prompt: hint("https://"))
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                field("Photo URL (optional)") {
                    TextField("Photo URL, optional", text: $photo, prompt: hint("https://"))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                if WishlistModel.photoValue(photo) != nil {
                    GiftPhoto(source: photo, size: 72)
                }
                field("Name") {
                    TextField("Name", text: $name, prompt: hint("What would you like?"))
                }
                field("Price (optional)") {
                    TextField("Price in US dollars, optional", text: $priceText, prompt: hint("0.00"))
                        .keyboardType(.decimalPad)
                }
                field("Note (optional)") {
                    TextField("Note, optional", text: $note,
                              prompt: hint("Add a color, size, or other detail"), axis: .vertical)
                        .lineLimit(2...4)
                }
                if let message { Text(message).foregroundStyle(.red) }
            }
            .disabled(saving)
            .frame(maxWidth: 520)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await save() }
            } label: {
                Text(saving ? "Saving…" : "Save")
                    .font(EvanescentStyle.font(17, .bold, relativeTo: .headline))
                    .foregroundStyle(canSave ? EvanescentStyle.buttonText : EvanescentStyle.muted)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(canSave ? EvanescentStyle.button : EvanescentStyle.control, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .frame(maxWidth: 520)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(EvanescentStyle.sheet)
        }
        .foregroundStyle(EvanescentStyle.ink)
        .background(EvanescentStyle.sheet.ignoresSafeArea())
        .interactiveDismissDisabled(saving)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !saving && !trimmedName.isEmpty }

    private func hint(_ text: String) -> Text {
        Text(text).foregroundStyle(EvanescentStyle.muted)
    }

    private func field<Content: View>(
        _ title: String, icon: String? = nil, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(EvanescentStyle.font(14, .bold, relativeTo: .subheadline))
                .accessibilityHidden(true)
            HStack(spacing: 8) {
                if let icon {
                    Image(icon).renderingMode(.template)
                        .accessibilityHidden(true)
                }
                content()
                    .font(EvanescentStyle.font(14, relativeTo: .body))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .background(EvanescentStyle.paper, in: .rect(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(EvanescentStyle.fieldBorder) }
        }
    }

    private func save() async {
        guard !saving, !trimmedName.isEmpty else { return }
        message = nil
        let trimmedLink = link.trimmingCharacters(in: .whitespacesAndNewlines)
        let url = WishlistModel.webURL(trimmedLink)
        let existingURL = item?.url.flatMap { $0 == trimmedLink ? $0 : nil }
        guard trimmedLink.isEmpty || url != nil || existingURL != nil else {
            message = "Enter a product link starting with https:// or http://."
            return
        }
        let enteredPrice = priceText.trimmingCharacters(in: .whitespacesAndNewlines)
        let price = WishlistModel.price(from: enteredPrice)
        guard enteredPrice.isEmpty || price != nil else {
            message = "Enter a price of zero or more."
            return
        }

        let photoLink = photo.trimmingCharacters(in: .whitespacesAndNewlines)
        let photoValue = WishlistModel.photoValue(photoLink) ?? item?.imageURL.flatMap { $0 == photoLink ? $0 : nil }
        guard photoLink.isEmpty || photoValue != nil else {
            message = "Enter an HTTPS image link."
            return
        }

        saving = true
        defer { saving = false }
        do {
            let saved = try await NetworkManager.shared.saveWish(
                id: item?.id,
                name: trimmedName,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                url: url?.absoluteString ?? existingURL,
                price: price,
                imageURL: photoValue
            )
            onAdd(saved)
        } catch {
            message = error.localizedDescription
        }
    }
}

private extension View {
    func wishlistRow() -> some View {
        listRowInsets(EdgeInsets(top: 7, leading: 20, bottom: 7, trailing: 20))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}
