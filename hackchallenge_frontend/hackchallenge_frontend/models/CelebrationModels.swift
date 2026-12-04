import Foundation

struct UserProfile: Decodable {
    let name: String
    let hobbies: String?
}

struct UpcomingDate: Decodable {
    let name: String
    let date: String
}

struct SpecialDay: Decodable, Identifiable {
    let id: Int
    let name: String
    let date: String
    let recurring: Bool
    let shared: Bool
}
