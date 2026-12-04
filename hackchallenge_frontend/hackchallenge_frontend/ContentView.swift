//
//  ContentView.swift
//  hackchallenge_frontend
//
//  Created by Cory Fan on 11/22/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            Tab("Home", systemImage: "house") {
                NavigationStack {
                    SignedInContent { HomeView() }
                }
            }
            Tab("Friends", systemImage: "person.2") {
                NavigationStack {
                    SignedInContent { FriendsTab() }
                }
            }
            Tab("Celebrate", systemImage: "party.popper") {
                NavigationStack { SignedInContent { CelebrateView() } }
            }
            Tab("Wishlists", systemImage: "gift") {
                NavigationStack { SignedInContent { WishlistsView() } }
            }
            Tab("Me", systemImage: "person") {
                NavigationStack { SignedInContent { MeView() } }
            }
        }
    }
}

private struct SignedInContent<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var email = ""
    @State private var password = ""
    @State private var message: String?
    @State private var signingIn = false
    private let api = NetworkManager.shared

    var body: some View {
        Group {
            if api.sessionToken == nil {
                Form {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress).textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $password)
                    Button("Sign in") {
                        signingIn = true
                        Task {
                            defer { signingIn = false }
                            do {
                                try await api.login(email: email, password: password)
                                password = ""
                            } catch {
                                message = error.localizedDescription
                            }
                        }
                    }
                    .disabled(signingIn || email.isEmpty || password.isEmpty)
                    if let message { Text(message) }
                }
                .navigationTitle("Evanescent")
            } else {
                content().id(api.sessionToken)
            }
        }
    }
}

private struct FriendsTab: View {
    @State private var friends: FriendsModel?
    @State private var message: String?
    private let api = NetworkManager.shared

    var body: some View {
        Group {
            if let friends {
                FriendsView(friendsModel: friends, onFriendsChanged: loadFriends)
                    .refreshable { await loadFriends() }
            } else if let message {
                VStack {
                    Text(message)
                    Button("Retry") { Task { await loadFriends() } }
                }
            } else {
                ProgressView()
            }
        }
        .task(id: api.sessionToken) {
            friends = nil
            message = nil
            if api.sessionToken != nil { await loadFriends() }
        }
    }

    private func loadFriends() async {
        message = nil
        do {
            friends = try await api.fetchFriends()
        } catch {
            guard !Task.isCancelled else { return }
            friends = nil
            message = error.localizedDescription
        }
    }
}

#Preview {
    ContentView()
}
