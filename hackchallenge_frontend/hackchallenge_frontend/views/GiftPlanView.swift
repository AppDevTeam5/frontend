import SwiftUI

struct GiftPlanView: View {
    let personID: Int
    var onChange: () -> Void = {}

    @Environment(\.dismiss) private var dismiss
    @State private var contact: Contact?
    @State private var deletedContact = false
    @State private var spending: BudgetSummary.PersonBudget?
    @State private var error: String?
    @State private var reload = 0
    @State private var newGift = false
    @State private var editingGift: PlannedGift?
    @State private var editingContact = false
    @State private var editingBudget = false
    @State private var showingIdeas = false

    var body: some View {
        List {
            if let contact {
                Section {
                    if let spending {
                        LabeledContent("Spent this year", value: spending.spent.formatted(.currency(code: "USD")))
                    }
                    if let budget = contact.budget {
                        LabeledContent("Limit", value: budget.formatted(.currency(code: "USD")))
                    }
                    if spending?.over_budget == true {
                        Label("Over budget", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.secondary)
                    }
                    Button("Set spending limit") { editingBudget = true }
                } header: {
                    Text("Budget")
                }

                Section {
                    ForEach(contact.gifts ?? []) { gift in
                        Button {
                            editingGift = gift
                        } label: {
                            HStack(spacing: 12) {
                                GiftPhoto(source: gift.imageURL, size: 48)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(gift.name).font(.headline)
                                    Text(gift.status.label).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8)
                                if let price = gift.price {
                                    Text(price, format: .currency(code: "USD"))
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                        .accessibilityHint("Opens gift details")
                    }
                    if contact.gifts?.isEmpty != false {
                        Text("No gifts planned yet.").foregroundStyle(.secondary)
                    }
                    Button("Add a gift", systemImage: "plus") { newGift = true }
                    Button("Get gift ideas", systemImage: "sparkles") { showingIdeas = true }
                } header: {
                    Text("Gifts")
                }
            } else if error == nil {
                ProgressView("Loading gift plan…")
            }
            if let error {
                Section {
                    Text(error).foregroundStyle(.secondary)
                    Button("Try again") { reload += 1 }
                }
            }
        }
        .navigationTitle(contact.map { "Gifts for \($0.name)" } ?? "Gift plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .toolbar {
            if contact?.linkedUserID == nil, contact != nil {
                Button("Edit contact") { editingContact = true }
            }
        }
        .task(id: reload) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $newGift, onDismiss: refresh) {
            GiftEditor(personID: personID)
        }
        .sheet(item: $editingGift, onDismiss: refresh) { gift in
            GiftEditor(personID: personID, gift: gift)
        }
        .sheet(isPresented: $editingContact, onDismiss: {
            if deletedContact {
                onChange()
                dismiss()
            } else {
                refresh()
            }
        }) {
            if let contact {
                ContactEditor(contact: contact) { deletedContact = true }
            }
        }
        .sheet(isPresented: $editingBudget, onDismiss: refresh) {
            BudgetAmountEditor(title: "Spending limit", amount: contact?.budget, canClear: true) { amount in
                _ = try await NetworkManager.shared.setContactBudget(id: personID, budget: amount)
            }
        }
        .sheet(isPresented: $showingIdeas, onDismiss: refresh) {
            if let contact { GiftIdeasView(personID: personID, name: contact.name) }
        }
    }

    private func refresh() {
        reload += 1
        onChange()
    }

    private func load() async {
        error = nil
        do {
            let account = try await NetworkManager.shared.contact(id: personID)
            try Task.checkCancellation()
            contact = account
            let summary = try await NetworkManager.shared.budgetSummary()
            try Task.checkCancellation()
            spending = summary.people.first { $0.person.id == personID }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }
}

private struct GiftEditor: View {
    let personID: Int
    let gift: PlannedGift?
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var price: String
    @State private var url: String
    @State private var image: String
    @State private var date: Date
    @State private var status: GiftStatus
    @State private var working = false
    @State private var deleting = false
    @State private var error: String?

    init(personID: Int, gift: PlannedGift? = nil) {
        self.personID = personID
        self.gift = gift
        _name = State(initialValue: gift?.name ?? "")
        _price = State(initialValue: gift?.price?.formatted(.number.grouping(.never)) ?? "")
        _url = State(initialValue: gift?.url ?? "")
        _image = State(initialValue: gift?.imageURL ?? "")
        _status = State(initialValue: gift?.status ?? .idea)
        let recordedDate = gift?.date.flatMap { OccasionDate.date(from: $0) }
        _date = State(initialValue: recordedDate ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Price in USD (optional)", text: $price).keyboardType(.decimalPad)
                    TextField("Product link (optional)", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Photo URL (optional)", text: $image)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if let product = WishlistModel.webURL(url) {
                        Link("Open product link", destination: product)
                    }
                    if WishlistModel.photoValue(image) != nil {
                        GiftPhoto(source: image, size: 72)
                    }
                }
                Section {
                    Picker("Status", selection: $status) {
                        ForEach(GiftStatus.allCases, id: \.self) { value in
                            Text(value.label).tag(value)
                        }
                    }
                    if status != .idea {
                        DatePicker("Purchase date", selection: $date, displayedComponents: .date)
                    }
                }
                if let error { Text(error).foregroundStyle(.secondary) }
                if gift != nil {
                    Button("Delete gift", role: .destructive) { deleting = true }
                }
            }
            .disabled(working)
            .navigationTitle(gift == nil ? "Add a gift" : "Edit gift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(working)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(working || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .confirmationDialog("Delete this gift?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete gift", role: .destructive) { Task { await remove() } }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private func save() async {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let price = price.trimmingCharacters(in: .whitespacesAndNewlines)
        let product = url.trimmingCharacters(in: .whitespacesAndNewlines)
        let image = image.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = WishlistModel.price(from: price)
        let productURL = WishlistModel.webURL(product)
        let photoValue = WishlistModel.photoValue(image) ?? gift?.imageURL.flatMap { $0 == image ? $0 : nil }
        guard price.isEmpty || amount != nil else { error = "Enter a valid price."; return }
        let existingURL = gift?.url.flatMap { $0 == product ? $0 : nil }
        guard product.isEmpty || productURL != nil || existingURL != nil else {
            error = "Enter a valid product link."
            return
        }
        guard image.isEmpty || photoValue != nil else { error = "Enter an HTTPS image link."; return }
        let input = GiftInput(
            name: name, price: amount, status: status, url: productURL?.absoluteString ?? existingURL,
            image_url: photoValue, date: status == .idea ? nil : OccasionDate.key(for: date)
        )
        await perform {
            _ = try await NetworkManager.shared.saveGift(input, personID: personID, giftID: gift?.id)
        }
    }

    private func remove() async {
        guard let gift else { return }
        await perform { try await NetworkManager.shared.deleteGift(id: gift.id) }
    }

    private func perform(_ operation: () async throws -> Void) async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        do {
            try await operation()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct GiftPhoto: View {
    let source: String?
    let size: CGFloat

    var body: some View {
        photo
            .frame(width: size, height: size)
            .clipShape(.rect(cornerRadius: 10))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var photo: some View {
        if let name = WishlistModel.photoAssetName(source), let bundled = UIImage(named: name) {
            Image(uiImage: bundled).resizable().scaledToFill()
        } else if let url = WishlistModel.photoURL(source) {
            AsyncImage(url: url) { phase in
                if let photo = phase.image {
                    photo.resizable().scaledToFill()
                } else {
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        Image("DesignWishGift").renderingMode(.template)
            .foregroundStyle(EvanescentStyle.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(EvanescentStyle.blush)
    }
}

struct BudgetAmountEditor: View {
    let title: String
    let canClear: Bool
    let onSave: (Decimal?) async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var input: String
    @State private var working = false
    @State private var error: String?

    init(title: String, amount: Decimal?, canClear: Bool, onSave: @escaping (Decimal?) async throws -> Void) {
        self.title = title
        self.canClear = canClear
        self.onSave = onSave
        _input = State(initialValue: amount?.formatted(.number.grouping(.never)) ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Amount in USD", text: $input).keyboardType(.decimalPad)
                    if let error { Text(error).foregroundStyle(.secondary) }
                }
                if canClear {
                    Button("Remove limit", role: .destructive) { Task { await save(nil) } }
                }
            }
            .disabled(working)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(working)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            guard let amount = WishlistModel.price(from: input.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                                error = "Enter a valid amount."
                                return
                            }
                            await save(amount)
                        }
                    }
                    .disabled(working || input.isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(working)
    }

    private func save(_ amount: Decimal?) async {
        guard !working else { return }
        working = true
        error = nil
        defer { working = false }
        do {
            try await onSave(amount)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct GiftBudgetView: View {
    @State private var summary: BudgetSummary?
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var error: String?
    @State private var editing = false
    @State private var reload = 0

    var body: some View {
        List {
            Stepper("Year \(year.formatted(.number.grouping(.never)))", value: $year, in: 1900...2200)
            if let summary, summary.year == year {
                Section("Yearly budget") {
                    LabeledContent("Limit", value: summary.yearly_budget.formatted(.currency(code: "USD")))
                    LabeledContent("Spent", value: summary.spent.formatted(.currency(code: "USD")))
                    LabeledContent("Remaining", value: summary.remaining.formatted(.currency(code: "USD")))
                    Button("Set yearly budget") { editing = true }
                }
                if !summary.people.isEmpty {
                    Section("By recipient") {
                        ForEach(summary.people) { row in
                            NavigationLink {
                                GiftPlanView(personID: row.id) { reload += 1 }
                            } label: {
                                LabeledContent(row.person.name, value: row.spent.formatted(.currency(code: "USD")))
                            }
                        }
                    }
                }
            } else if error == nil {
                ProgressView("Loading budget…")
            }
            if let error {
                Text(error)
                Button("Try again") { reload += 1 }
            }
        }
        .navigationTitle("Gift budget")
        .task(id: [year, reload]) { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $editing, onDismiss: { reload += 1 }) {
            BudgetAmountEditor(title: "Yearly budget", amount: summary?.yearly_budget, canClear: false) { amount in
                if let amount { try await NetworkManager.shared.setYearlyBudget(amount) }
            }
        }
    }

    private func load() async {
        let requestedYear = year
        error = nil
        do {
            let result = try await NetworkManager.shared.budgetSummary(year: requestedYear)
            try Task.checkCancellation()
            if requestedYear == year { summary = result }
        } catch {
            if !Task.isCancelled && requestedYear == year { self.error = error.localizedDescription }
        }
    }
}
