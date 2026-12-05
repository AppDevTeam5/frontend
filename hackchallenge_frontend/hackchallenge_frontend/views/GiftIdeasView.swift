import SwiftUI

struct GiftIdeasView: View {
    let personID: Int
    let name: String
    @Environment(\.dismiss) private var dismiss
    @State private var occasion = ""
    @State private var answers = GiftPreferences()
    @State private var memory = ""
    @State private var experience: String?
    @State private var budget: String?
    @State private var customBudget = ""
    @State private var ideas: [GiftIdea] = []
    @State private var savedIdeas: [GiftIdea] = []
    @State private var savedIdeasError: String?
    @State private var loading = false
    @State private var error: String?
    @State private var notice: String?

    init(personID: Int, name: String, occasion: String = "") {
        self.personID = personID
        self.name = name
        _occasion = State(initialValue: String(occasion.prefix(100)))
    }

    private var isExperience: Bool { answers.kind == "Something to do" }
    private var memoryTooLong: Bool { (preferences.memory?.unicodeScalars.count ?? 0) > 300 }

    private var customMaximum: Decimal? {
        let separator = Locale.current.decimalSeparator ?? "."
        let parts = customBudget.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: separator)
        guard !parts[0].isEmpty, parts.count <= 2,
              parts.count == 1 || (1...2).contains(parts[1].count),
              parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let amount = Decimal(string: parts.joined(separator: "."), locale: Locale(identifier: "en_US_POSIX")),
              (0...100_000).contains(amount) else { return nil }
        return amount
    }

    private var preferences: GiftPreferences {
        var result = answers
        if isExperience {
            result.activity = experience
            result.size = nil
        }
        if result.style == "Sentimental" {
            let detail = memory.trimmingCharacters(in: .whitespacesAndNewlines)
            result.memory = detail.isEmpty ? nil : detail
        }
        switch budget {
        case "$25": result.maxPrice = 25
        case "$50": result.maxPrice = 50
        case "$100": result.maxPrice = 100
        case "Custom": result.maxPrice = customMaximum
        default: break
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What are you celebrating?", text: $occasion)
                } header: {
                    Text("Ideas for \(name)")
                }
                .disabled(loading)

                Section("Quick picks") {
                    GiftQuestion("What should it feel like?", options: ["Useful", "Sentimental", "Funny"],
                                 selection: $answers.style)
                    if answers.style == "Sentimental" {
                        TextField("What reminds you of them?", text: $memory, axis: .vertical)
                        if memoryTooLong {
                            Text("Use 300 characters or fewer.").font(.footnote)
                        }
                    }
                    GiftQuestion("What kind of gift?", options: ["Something to unwrap", "Something to do"],
                                 selection: $answers.kind)
                    GiftQuestion("Maximum spend (USD)", options: ["$25", "$50", "$100", "Custom"],
                                 selection: $budget)
                    if budget == "Custom" {
                        TextField("Enter amount", text: $customBudget)
                            .keyboardType(.decimalPad)
                        if !customBudget.isEmpty && customMaximum == nil {
                            Text("Enter an amount from $0 to $100,000 with up to two decimal places.")
                                .font(.footnote)
                        }
                    }
                    DisclosureGroup("More options") {
                        if isExperience {
                            GiftQuestion("What would they enjoy?", options: ["Make something", "Go somewhere", "Relax"],
                                         selection: $experience)
                        } else {
                            GiftQuestion("What would they do with it?", options: ["Build it", "Use it", "Display it"],
                                         selection: $answers.activity)
                            GiftQuestion("How big?", options: ["Fits in a pocket", "Fits on a shelf", "Makes a statement"],
                                         selection: $answers.size)
                        }
                        GiftQuestion("What’s the appeal?", options: ["Tastes good", "Smells good", "Looks good"],
                                     selection: $answers.appeal)
                    }
                }
                .disabled(loading)

                Section {
                    Button(ideas.isEmpty ? "Find gift ideas" : "Show more ideas") {
                        Task { await generate() }
                    }
                    .disabled(loading || (budget == "Custom" && customMaximum == nil) || memoryTooLong)
                } footer: {
                    Text("Skip any question. Tap a selected answer to clear it.")
                }
                if loading {
                    ProgressView("Finding ideas…")
                }
                if let error { Text(error).foregroundStyle(.secondary) }
                if let notice { Text(notice).foregroundStyle(.secondary) }
                if !ideas.isEmpty {
                    Section("Gift ideas") {
                        ForEach(ideas) { idea in
                            SuggestionCard(idea: idea, canPlanGift: true, onChange: changeIdea)
                        }
                    }
                }
                let savedOnly = savedIdeas.filter { saved in !ideas.contains { $0.id == saved.id } }
                if !savedOnly.isEmpty {
                    Section("Saved ideas") {
                        ForEach(savedOnly) { idea in
                            SuggestionCard(idea: idea, canPlanGift: true, onChange: changeIdea)
                        }
                    }
                }
                if let savedIdeasError {
                    Section {
                        Text(savedIdeasError).foregroundStyle(.secondary)
                        Button("Retry loading saved ideas") { Task { await loadSavedIdeas() } }
                    }
                }
            }
            .task { await loadSavedIdeas() }
            .navigationTitle("Gift ideas")
            .onChange(of: occasion) { resetIdeas() }
            .onChange(of: preferences) { resetIdeas() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func loadSavedIdeas() async {
        savedIdeasError = nil
        do {
            let latest = try await NetworkManager.shared.savedGiftIdeas(personID: personID)
            try Task.checkCancellation()
            savedIdeas = latest
        } catch {
            if !Task.isCancelled { savedIdeasError = error.localizedDescription }
        }
    }

    private func changeIdea(_ updated: GiftIdea) {
        if updated.status == "dismissed" {
            ideas.removeAll { $0.id == updated.id }
            savedIdeas.removeAll { $0.id == updated.id }
            return
        }
        if let index = ideas.firstIndex(where: { $0.id == updated.id }) {
            ideas[index] = updated
        }
        if let index = savedIdeas.firstIndex(where: { $0.id == updated.id }) {
            savedIdeas[index] = updated
        } else if updated.status == "saved" {
            savedIdeas.insert(updated, at: 0)
        }
    }

    private func resetIdeas() {
        ideas = []
        error = nil
        notice = nil
    }

    private func generate() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        error = nil
        notice = nil
        let selectedPreferences = preferences
        do {
            let batch = try await NetworkManager.shared.fetchGiftIdeas(
                personID: personID,
                occasion: occasion.trimmingCharacters(in: .whitespacesAndNewlines),
                refresh: !ideas.isEmpty,
                preferences: selectedPreferences
            )
            var seen = Set(ideas.map { normalizedTitle($0.title) })
            let added = batch.filter { idea in
                if let limit = selectedPreferences.maxPrice, (idea.price.map { $0 > limit } ?? true) {
                    return false
                }
                return seen.insert(normalizedTitle(idea.title)).inserted
            }
            ideas.append(contentsOf: added)
            if added.isEmpty { notice = "No new ideas matched. Try again or change a pick." }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func normalizedTitle(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

private struct GiftQuestion: View {
    let title: String
    let options: [String]
    @Binding var selection: String?

    init(_ title: String, options: [String], selection: Binding<String?>) {
        self.title = title
        self.options = options
        _selection = selection
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { choices.fixedSize(horizontal: true, vertical: false) }
                VStack(alignment: .leading, spacing: 6) { choices }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var choices: some View {
        ForEach(options, id: \.self) { option in
            Button {
                selection = selection == option ? nil : option
            } label: {
                Text(option)
                    .font(.subheadline)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 8)
                    .frame(minHeight: 44)
                    .foregroundStyle(selection == option ? Color.white : Color.primary)
                    .background(selection == option ? Color.accentColor : Color(.secondarySystemFill), in: Capsule())
            }
            .buttonStyle(.borderless)
            .accessibilityAddTraits(selection == option ? .isSelected : [])
        }
    }
}
