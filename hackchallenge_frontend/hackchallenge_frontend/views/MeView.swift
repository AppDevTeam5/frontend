import SwiftUI

struct MeView: View {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .dark
    @State private var profile: UserProfile?
    @State private var hobbies = ""
    @State private var giftNotes = ""
    @State private var loading = false
    @State private var saving = false
    @State private var message: String?
    private let api = NetworkManager.shared

    private var hasChanges: Bool {
        hobbies != (profile?.hobbies ?? "") || giftNotes != (profile?.additional_info ?? "")
    }

    var body: some View {
        Form {
            if let profile {
                Section {
                    Label(profile.name, systemImage: "person.crop.circle")
                        .font(.title2.bold())
                }
                Section {
                    TextField("Hobbies and interests", text: $hobbies, axis: .vertical)
                        .lineLimit(2...4)
                        .onChange(of: hobbies) { message = nil }
                    TextField("Something I’d love to try", text: $giftNotes, axis: .vertical)
                        .lineLimit(2...4)
                        .onChange(of: giftNotes) { message = nil }
                } header: {
                    Text("Your friend card")
                } footer: {
                    Text("Both answers are optional. Friends can see what you save on your card, and it can help tailor gift ideas.")
                }
                .disabled(loading || saving)
                Button("Save profile") { Task { await save() } }
                    .disabled(loading || saving || !hasChanges)
            } else if message == nil {
                ProgressView("Loading profile…")
            }
            if let message {
                Text(message)
                if profile == nil {
                    Button("Try again") { Task { await load() } }
                }
            }
            Section {
                NavigationLink("Gift budget") { GiftBudgetView() }
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppAppearance.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            }
        }
        .navigationTitle("Me")
        .task {
            if !saving && (profile == nil || !hasChanges) { await load() }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        message = nil
        do {
            let result = try await api.fetchProfile()
            try Task.checkCancellation()
            fill(result)
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    private func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            fill(try await api.updateProfile(hobbies: hobbies, giftNotes: giftNotes))
            message = "Profile saved."
        } catch {
            message = error.localizedDescription
        }
    }

    private func fill(_ result: UserProfile) {
        profile = result
        hobbies = result.hobbies ?? ""
        giftNotes = result.additional_info ?? ""
    }
}
