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
                                       body: [String: String]? = nil) async throws -> T {
        let address = ProcessInfo.processInfo.environment["GIFT_API_URL"] ?? "http://localhost:8000"
        guard let base = URL(string: address) else { throw URLError(.badURL) }
        var request = URLRequest(url: base.appendingPathComponent("api/" + path))
        request.httpMethod = method
        let token = sessionToken
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = try JSONEncoder().encode(body)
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
        let session: Session = try await request("login/", method: "POST", body: ["email": email, "password": password])
        sessionToken = session.session_token
    }

    func fetchFriends() async throws -> FriendsModel {
        try await request("friends/")
    }

    func fetchWishlist(for friendID: Int) async throws -> WishlistModel {
        try await request("users/\(friendID)/wishlist/")
    }

    func fetchWishlist() async throws -> WishlistModel {
        try await request("wishlist/")
    }

    func setClaim(for id: Int, reserved: Bool) async throws -> WishlistModel.Item {
        try await request("wishlist/\(id)/claim/", method: reserved ? "POST" : "DELETE")
    }
}
