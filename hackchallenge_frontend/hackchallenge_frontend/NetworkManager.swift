import Foundation
import Observation

@Observable
final class NetworkManager {
    static let shared = NetworkManager()
    private(set) var sessionToken: String?
    private(set) var userName = ""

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
        if !query.isEmpty {
            components.queryItems = query
            components.percentEncodedQuery = components.percentEncodedQuery?
                .replacingOccurrences(of: "+", with: "%2B")
        }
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
            if http.statusCode == 401, token == sessionToken {
                sessionToken = nil
                userName = ""
            }
            throw (try? JSONDecoder().decode(ServerError.self, from: data))
                ?? ServerError(error: "Server returned HTTP \(http.statusCode).")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private struct Session: Decodable {
        struct User: Decodable { let name: String }
        let user: User
        let session_token: String
    }

    func login(email: String, password: String) async throws {
        let body = try JSONEncoder().encode(["email": email, "password": password])
        let session: Session = try await request("login/", method: "POST", body: body)
        userName = session.user.name
        sessionToken = session.session_token
    }

    func register(email: String, password: String, name: String, birthMonth: Int, birthDay: Int) async throws {
        struct Registration: Encodable {
            let email, password, name: String
            let birth_month, birth_day: Int
        }
        let registration = Registration(
            email: email, password: password, name: name,
            birth_month: birthMonth, birth_day: birthDay
        )
        let body = try JSONEncoder().encode(registration)
        let session: Session = try await request("register/", method: "POST", body: body)
        userName = session.user.name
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

    func fetchGiftIdeas(personID: Int, occasion: String, refresh: Bool,
                        preferences: GiftPreferences? = nil) async throws -> [GiftIdea] {
        struct Request: Encodable {
            let occasion: String
            let refresh: Bool
            let preferences: GiftPreferences?
        }
        struct Reply: Decodable {
            let suggestions: [GiftIdea]
            let questionnaire_applied: Bool?
        }
        let choices = preferences == GiftPreferences() ? nil : preferences
        let body = try JSONEncoder().encode(Request(occasion: occasion, refresh: refresh, preferences: choices))
        let reply: Reply = try await request("people/\(personID)/suggestions/", method: "POST", body: body)
        if choices != nil && reply.questionnaire_applied != true {
            throw ServerError(error: "The gift questionnaire isn’t available on this server yet.")
        }
        return reply.suggestions
    }

    func fetchWishlist(for friendID: Int) async throws -> WishlistModel {
        try await request("users/\(friendID)/wishlist/")
    }

    func fetchWishlist() async throws -> WishlistModel {
        try await request("wishlist/")
    }

    func addWish(name: String, note: String, url: String? = nil, price: Decimal? = nil) async throws -> WishlistModel.Item {
        struct WishRequest: Encodable {
            let name: String
            let note: String
            let url: String?
            let price: Decimal?
        }
        let body = try JSONEncoder().encode(WishRequest(name: name, note: note, url: url, price: price))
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

    func upcomingDates(start: String? = nil, days: Int = 30) async throws -> [UpcomingDate] {
        struct Reply: Decodable {
            let upcoming: [UpcomingDate]
            let start: String?
        }
        var query = [URLQueryItem(name: "days", value: String(days))]
        if let start { query.append(URLQueryItem(name: "start", value: start)) }
        let reply: Reply = try await request("upcoming/", query: query)
        if let start, reply.start != start {
            throw ServerError(error: "This server doesn’t support the month calendar yet.")
        }
        return reply.upcoming
    }

    func specialDays() async throws -> [SpecialDay] {
        struct Reply: Decodable { let special_days: [SpecialDay] }
        let reply: Reply = try await request("special-days/")
        return reply.special_days
    }

    func addSpecialDay(name: String, date: Date, recurring: Bool) async throws -> SpecialDay {
        struct NewDay: Encodable { let name: String; let date: String; let recurring: Bool }
        let day = NewDay(name: name, date: OccasionDate.key(for: date), recurring: recurring)
        return try await request("special-days/", method: "POST", body: JSONEncoder().encode(day))
    }
}
