//
//  ContentView.swift
//  hackchallenge_frontend
//
//  Created by Cory Fan on 11/22/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        if NetworkManager.shared.sessionToken == nil {
            NavigationStack {
                SignInView()
                    .navigationTitle("Evanescent")
            }
        } else {
            TabView {
                Tab("Home", systemImage: "house") { NavigationStack { HomeView() } }
                Tab("Friends", systemImage: "person.2") { NavigationStack { FriendsTab() } }
                Tab("Celebrate", systemImage: "party.popper") { NavigationStack { CelebrateView() } }
                Tab("Wishlists", systemImage: "gift") { NavigationStack { WishlistsView() } }
                Tab("Me", systemImage: "person") { NavigationStack { MeView() } }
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
        .task { await loadFriends() }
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
