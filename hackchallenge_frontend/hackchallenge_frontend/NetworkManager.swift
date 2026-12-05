import Foundation
import Observation

@Observable
final class NetworkManager {
    static let shared = NetworkManager()
    private(set) var sessionToken: String?
    private(set) var userName = ""
    private(set) var userID: Int?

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
                userID = nil
            }
            throw (try? JSONDecoder().decode(ServerError.self, from: data))
                ?? ServerError(error: "Server returned HTTP \(http.statusCode).")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private struct Session: Decodable {
        struct User: Decodable { let name: String; let id: Int? }
        let user: User
        let session_token: String
    }

    func login(email: String, password: String) async throws {
        let body = try JSONEncoder().encode(["email": email, "password": password])
        let session: Session = try await request("login/", method: "POST", body: body)
        userName = session.user.name
        userID = session.user.id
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
        userID = session.user.id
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

    func addWish(name: String, note: String, url: String? = nil, price: Decimal? = nil,
                 imageURL: String? = nil) async throws -> WishlistModel.Item {
        try await saveWish(id: nil, name: name, note: note, url: url, price: price, imageURL: imageURL)
    }

    func saveWish(id: Int?, name: String, note: String, url: String?, price: Decimal?,
                  imageURL: String?) async throws -> WishlistModel.Item {
        struct WishRequest: Encodable {
            let name: String
            let note: String
            let url: String?
            let price: Decimal?
            let imageURL: String?

            enum CodingKeys: String, CodingKey {
                case name, note, url, price
                case imageURL = "image_url"
            }

            func encode(to encoder: Encoder) throws {
                var values = encoder.container(keyedBy: CodingKeys.self)
                try values.encode(name, forKey: .name)
                try values.encode(note, forKey: .note)
                try values.encode(url, forKey: .url)
                try values.encode(price, forKey: .price)
                try values.encode(imageURL, forKey: .imageURL)
            }
        }
        let body = try JSONEncoder().encode(
            WishRequest(name: name, note: note, url: url, price: price, imageURL: imageURL)
        )
        if let id {
            return try await request("wishlist/\(id)/", method: "PATCH", body: body)
        }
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

extension NetworkManager {
    func contacts() async throws -> [Contact] {
        struct Reply: Decodable { let people: [Contact] }
        let reply: Reply = try await request("people/")
        return reply.people
    }

    func contact(id: Int) async throws -> Contact {
        try await request("people/\(id)/")
    }

    func saveContact(_ details: ContactInput, id: Int? = nil) async throws -> Contact {
        let body = try JSONEncoder().encode(details)
        if let id {
            return try await request("people/\(id)/", method: "PATCH", body: body)
        }
        return try await request("people/", method: "POST", body: body)
    }

    func deleteContact(id: Int) async throws {
        let _: Contact = try await request("people/\(id)/", method: "DELETE")
    }

    func setContactBudget(id: Int, budget: Decimal?) async throws -> Contact {
        let body = try JSONEncoder().encode(["budget": budget])
        return try await request("people/\(id)/", method: "PATCH", body: body)
    }

    func saveGift(_ details: GiftInput, personID: Int, giftID: Int? = nil) async throws -> PlannedGift {
        let body = try JSONEncoder().encode(details)
        if let giftID {
            return try await request("gifts/\(giftID)/", method: "PATCH", body: body)
        }
        return try await request("people/\(personID)/gifts/", method: "POST", body: body)
    }

    func deleteGift(id: Int) async throws {
        let _: PlannedGift = try await request("gifts/\(id)/", method: "DELETE")
    }

    func budgetSummary(year: Int? = nil) async throws -> BudgetSummary {
        let query = year.map { [URLQueryItem(name: "year", value: String($0))] } ?? []
        return try await request("budget/", query: query)
    }

    func setYearlyBudget(_ budget: Decimal) async throws {
        let body = try JSONEncoder().encode(["yearly_budget": budget])
        let _: UserProfile = try await request("me/", method: "PATCH", body: body)
    }

    func savedGiftIdeas(personID: Int) async throws -> [GiftIdea] {
        struct Reply: Decodable { let suggestions: [GiftIdea] }
        let reply: Reply = try await request("people/\(personID)/suggestions/")
        return reply.suggestions.filter { $0.status == "saved" }
    }

    func setIdeaStatus(id: Int, status: SuggestionStatus) async throws -> GiftIdea {
        let body = try JSONEncoder().encode(["status": status])
        return try await request("suggestions/\(id)/", method: "PATCH", body: body)
    }

    func planGift(ideaID: Int) async throws -> PlannedGift {
        try await request("suggestions/\(ideaID)/to-gift/", method: "POST")
    }

    func events() async throws -> EventList {
        try await request("events/")
    }

    func event(id: Int) async throws -> EventRecord {
        try await request("events/\(id)/")
    }

    func saveEvent(_ details: EventInput, id: Int? = nil) async throws -> EventRecord {
        let body = try JSONEncoder().encode(details)
        if let id {
            return try await request("events/\(id)/", method: "PATCH", body: body)
        }
        return try await request("events/", method: "POST", body: body)
    }

    func deleteEvent(id: Int) async throws {
        let _: EventRecord = try await request("events/\(id)/", method: "DELETE")
    }

    func invitations() async throws -> [EventInvitation] {
        struct Reply: Decodable { let invitations: [EventInvitation] }
        let reply: Reply = try await request("invitations/")
        return reply.invitations
    }

    func answerInvitation(id: Int, accept: Bool) async throws -> EventInvitation {
        let action = accept ? "accept" : "decline"
        return try await request("invitations/\(id)/\(action)/", method: "POST")
    }

    func inviteToEvent(eventID: Int, friendID: Int) async throws -> EventRecord.Guest {
        let body = try JSONEncoder().encode(["user_id": friendID])
        return try await request("events/\(eventID)/invitations/", method: "POST", body: body)
    }

    func cancelEventInvitation(eventID: Int, friendID: Int) async throws {
        let _: EventRecord.Guest = try await request("events/\(eventID)/invitations/\(friendID)/", method: "DELETE")
    }

    func eventIdeas(eventID: Int, generate: Bool, refresh: Bool = false) async throws -> [GiftIdea] {
        struct Reply: Decodable { let suggestions: [GiftIdea] }
        let path = "events/\(eventID)/suggestions/"
        if generate {
            let body = try JSONEncoder().encode(["refresh": refresh])
            let reply: Reply = try await request(path, method: "POST", body: body)
            return reply.suggestions
        }
        let reply: Reply = try await request(path)
        return reply.suggestions
    }
}
