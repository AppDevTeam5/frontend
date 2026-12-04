import SwiftUI

struct FriendInvitesView: View {
    let onAccepted: () async -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var matches: [FriendSearchResult] = []
    @State private var requests: [FriendRequest] = []
    @State private var sent: Set<Int> = []
    @State private var searching = false
    @State private var searched = false
    @State private var sending = false
    @State private var message: String?
    private let api = NetworkManager.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Find a friend") {
                    TextField("Name or email", text: $query)
                        .textInputAutocapitalization(.never)
                        .onChange(of: query) { matches = []; searched = false }
                    Button("Search") { Task { await search() } }
                        .disabled(searching || query.trimmingCharacters(in: .whitespaces).isEmpty)
                    if searching {
                        ProgressView()
                    } else if searched && matches.isEmpty {
                        Text("No one matches that search.").foregroundStyle(.secondary)
                    }
                    ForEach(matches) { person in
                        HStack {
                            Text(person.name)
                            Spacer()
                            if sent.contains(person.id) || person.friend_status == "request_sent" {
                                Text("Invite sent").foregroundStyle(.secondary)
                            } else if person.friend_status == nil {
                                Button("Invite") { Task { await invite(person.id) } }
                                    .buttonStyle(.borderless)
                                    .disabled(sending)
                            }
                        }
                    }
                }
                if !requests.isEmpty {
                    Section("Received requests") {
                        ForEach(requests) { request in
                            HStack {
                                Text(request.requester.name)
                                Spacer()
                                Button("Accept") { Task { await accept(request.id) } }
                                    .buttonStyle(.borderless)
                                    .disabled(sending)
                            }
                        }
                    }
                }
                if let message { Text(message) }
            }
            .navigationTitle("Friends and invites")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await loadRequests() }
        }
    }

    private func search() async {
        guard !searching else { return }
        searching = true
        defer { searching = false }
        message = nil
        let term = query.trimmingCharacters(in: .whitespaces)
        do {
            let results = try await api.searchPeople(term)
            if term == query.trimmingCharacters(in: .whitespaces) {
                matches = results
                searched = true
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func loadRequests() async {
        do {
            requests = try await api.receivedFriendRequests()
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    private func invite(_ id: Int) async {
        guard !sending else { return }
        sending = true
        defer { sending = false }
        message = nil
        do {
            try await api.inviteFriend(id: id)
            sent.insert(id)
        } catch {
            message = error.localizedDescription
        }
    }

    private func accept(_ id: Int) async {
        guard !sending else { return }
        sending = true
        defer { sending = false }
        message = nil
        do {
            try await api.acceptFriendRequest(id: id)
            requests.removeAll { $0.id == id }
            await onAccepted()
        } catch {
            message = error.localizedDescription
        }
    }
}
