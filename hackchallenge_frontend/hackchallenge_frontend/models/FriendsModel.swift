import Foundation

struct FriendsModel: Decodable {
    var friends: [Friend] = []
    var friendIDs: [Int] { friends.map(\.id) }

    struct Friend: Decodable, Identifiable {
        let id: Int
        let name: String
        let birthMonth: Int
        let birthDay: Int
        let personID: Int?
        // Optional display details supplied by the mock feed.
        var occasion = "Birthday"
        var occasionDate: Date?
        var wishCount: Int?
        var isGroup = false

        var daysUntilOccasion: Int {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            let birthday = DateComponents(month: birthMonth, day: birthDay)
            let nextDate = occasionDate ?? calendar.nextDate(
                after: today.addingTimeInterval(-1), matching: birthday, matchingPolicy: .nextTime
            ) ?? today
            return calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: nextDate)).day ?? 0
        }

        enum CodingKeys: String, CodingKey {
            case id, name
            case birthMonth = "birth_month"
            case birthDay = "birth_day"
            case personID = "person_id"
        }
    }
}

struct FriendSearchResult: Decodable, Identifiable {
    let id: Int
    let name: String
    let friend_status: String?
}

struct FriendRequest: Decodable, Identifiable {
    struct Person: Decodable { let name: String }
    let id: Int
    let requester: Person
}

struct GiftIdea: Decodable, Identifiable {
    let id: Int
    let title: String
    let price: Decimal?
    let reason: String
    var fromWishlist: Bool?
    var status: String?
    var plannedGiftID: Int?

    enum CodingKeys: String, CodingKey {
        case id, title, price, reason, status
        case plannedGiftID = "planned_gift_id"
        case fromWishlist = "from_wishlist"
    }
}

struct GiftPreferences: Encodable, Equatable {
    var style: String?
    var kind: String?
    var activity: String?
    var size: String?
    var appeal: String?
    var memory: String?
    var maxPrice: Decimal?

    enum CodingKeys: String, CodingKey {
        case style, kind, activity, size, appeal, memory
        case maxPrice = "max_price"
    }
}
