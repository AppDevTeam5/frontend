import SwiftUI

struct MeView: View {
    @State private var profile: UserProfile?
    @State private var hobbies = ""
    @State private var loading = false
    @State private var saving = false
    @State private var message: String?
    private let api = NetworkManager.shared

    var body: some View {
        Form {
            if let profile {
                Section("Your profile") {
                    LabeledContent("Name", value: profile.name)
                    TextField("Hobbies", text: $hobbies, axis: .vertical)
                        .lineLimit(2...5)
                        .disabled(loading || saving)
                        .onChange(of: hobbies) { message = nil }
                    Button("Save hobbies") { Task { await save() } }
                        .disabled(loading || saving || hobbies == (profile.hobbies ?? ""))
                }
            } else if message == nil {
                ProgressView("Loading profile…")
            }
            if let message {
                Text(message)
                if profile == nil {
                    Button("Try again") { Task { await load() } }
                }
            }
        }
        .navigationTitle("Me")
        .task {
            if !saving && (profile == nil || hobbies == (profile?.hobbies ?? "")) {
                await load()
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        message = nil
        do {
            let result = try await api.fetchProfile()
            try Task.checkCancellation()
            profile = result
            hobbies = result.hobbies ?? ""
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    private func save() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        do {
            let result = try await api.saveHobbies(hobbies)
            profile = result
            hobbies = result.hobbies ?? ""
            message = "Hobbies saved."
        } catch {
            message = error.localizedDescription
        }
    }
}
