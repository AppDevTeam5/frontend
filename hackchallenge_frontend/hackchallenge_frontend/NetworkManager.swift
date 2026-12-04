import Foundation
import Observation

@Observable
final class NetworkManager {
    static let shared = NetworkManager()
    private(set) var sessionToken: String?

    private init() {}

    private struct ServerError: Decodable, LocalizedError {
        let error: String
        var errorDescription: String? { error }
    }

    private func request<T: Decodable>(_ path: String, method: String = "GET",
                                       body: Data? = nil, query: [URLQueryItem] = []) async throws -> T {
        let address = ProcessInfo.processInfo.environment["GIFT_API_URL"] ?? "http://localhost:8000"
        guard let base = URL(string: address) else { throw URLError(.badURL) }
        let endpoint = base.appendingPathComponent("api/" + path)
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw URLError(.badURL)
        }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        let token = sessionToken
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401, token == sessionToken { sessionToken = nil }
            throw (try? JSONDecoder().decode(ServerError.self, from: data))
                ?? ServerError(error: "Server returned HTTP \(http.statusCode).")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func login(email: String, password: String) async throws {
        struct Session: Decodable { let session_token: String }
        let body = try JSONEncoder().encode(["email": email, "password": password])
        let session: Session = try await request("login/", method: "POST", body: body)
        sessionToken = session.session_token
    }

    func fetchFriends() async throws -> FriendsModel {
        try await request("friends/")
    }

    func searchPeople(_ name: String) async throws -> [FriendSearchResult] {
        struct Reply: Decodable { let users: [FriendSearchResult] }
        let reply: Reply = try await request("users/search/", query: [URLQueryItem(name: "q", value: name)])
        return reply.users
    }

    func receivedFriendRequests() async throws -> [FriendRequest] {
        struct Reply: Decodable { let received: [FriendRequest] }
        let reply: Reply = try await request("friends/requests/")
        return reply.received
    }

    func inviteFriend(id: Int) async throws {
        let body = try JSONEncoder().encode(["user_id": id])
        let _: FriendRequest = try await request("friends/requests/", method: "POST", body: body)
    }

    func acceptFriendRequest(id: Int) async throws {
        let _: FriendRequest = try await request("friends/requests/\(id)/accept/", method: "POST")
    }

    func fetchGiftIdeas(personID: Int, occasion: String, refresh: Bool) async throws -> [GiftIdea] {
        struct Request: Encodable { let occasion: String; let refresh: Bool }
        struct Reply: Decodable { let suggestions: [GiftIdea] }
        let body = try JSONEncoder().encode(Request(occasion: occasion, refresh: refresh))
        let reply: Reply = try await request("people/\(personID)/suggestions/", method: "POST", body: body)
        return reply.suggestions
    }

    func fetchWishlist(for friendID: Int) async throws -> WishlistModel {
        try await request("users/\(friendID)/wishlist/")
    }

    func fetchWishlist() async throws -> WishlistModel {
        try await request("wishlist/")
    }

    func addWish(name: String, note: String) async throws -> WishlistModel.Item {
        let body = try JSONEncoder().encode(["name": name, "note": note])
        return try await request("wishlist/", method: "POST", body: body)
    }

    func removeWish(id: Int) async throws {
        let _: WishlistModel.Item = try await request("wishlist/\(id)/", method: "DELETE")
    }

    func setClaim(for id: Int, reserved: Bool) async throws -> WishlistModel.Item {
        try await request("wishlist/\(id)/claim/", method: reserved ? "POST" : "DELETE")
    }

    func fetchProfile() async throws -> UserProfile {
        try await request("me/")
    }

    func updateProfile(hobbies: String, giftNotes: String) async throws -> UserProfile {
        let body = try JSONEncoder().encode(["hobbies": hobbies, "additional_info": giftNotes])
        return try await request("me/", method: "PATCH", body: body)
    }

    func upcomingDates() async throws -> [UpcomingDate] {
        struct Reply: Decodable { let upcoming: [UpcomingDate] }
        let reply: Reply = try await request("upcoming/")
        return reply.upcoming
    }

    func specialDays() async throws -> [SpecialDay] {
        struct Reply: Decodable { let special_days: [SpecialDay] }
        let reply: Reply = try await request("special-days/")
        return reply.special_days
    }

    func addSpecialDay(name: String, date: Date, recurring: Bool) async throws -> SpecialDay {
        struct NewDay: Encodable { let name: String; let date: String; let recurring: Bool }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        let day = NewDay(name: name, date: formatter.string(from: date), recurring: recurring)
        return try await request("special-days/", method: "POST", body: JSONEncoder().encode(day))
    }
}
