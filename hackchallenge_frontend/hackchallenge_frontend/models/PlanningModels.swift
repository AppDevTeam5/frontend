import Foundation

struct Contact: Decodable, Identifiable {
    let id: Int
    let name: String
    let birthMonth: Int
    let birthDay: Int
    let birthYear: Int?
    let linkedUserID: Int?
    let hobbies: String?
    let additionalInfo: String?
    let relationship: String?
    let budget: Decimal?
    let gifts: [PlannedGift]?

    enum CodingKeys: String, CodingKey {
        case id, name, hobbies, relationship, budget, gifts
        case birthMonth = "birth_month"
        case birthDay = "birth_day"
        case birthYear = "birth_year"
        case linkedUserID = "linked_user_id"
        case additionalInfo = "additional_info"
    }
}

struct ContactInput: Encodable {
    let name: String
    let birth_month: Int
    let birth_day: Int
    let hobbies: String
    let additional_info: String
    let relationship: String
}

enum GiftStatus: String, Codable, CaseIterable {
    case idea, bought, given

    var label: String {
        switch self {
        case .idea: "Planned"
        case .bought: "Bought"
        case .given: "Given"
        }
    }
}

struct PlannedGift: Decodable, Identifiable {
    let id: Int
    let name: String
    let price: Decimal?
    let status: GiftStatus
    let url: String?
    let imageURL: String?
    let date: String?

    enum CodingKeys: String, CodingKey {
        case id, name, price, status, url, date
        case imageURL = "image_url"
    }
}

struct GiftInput: Encodable {
    let name: String
    let price: Decimal?
    let status: GiftStatus
    let url: String?
    let image_url: String?
    let date: String?

    enum CodingKeys: CodingKey { case name, price, status, url, image_url, date }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(name, forKey: .name)
        try values.encode(status, forKey: .status)
        try values.encode(price, forKey: .price)
        try values.encode(url, forKey: .url)
        try values.encode(image_url, forKey: .image_url)
        try values.encode(date, forKey: .date)
    }
}

struct BudgetSummary: Decodable {
    struct PersonBudget: Decodable, Identifiable {
        struct Recipient: Decodable {
            let id: Int
            let name: String
        }

        let person: Recipient
        let budget: Decimal?
        let spent: Decimal
        let remaining: Decimal?
        let over_budget: Bool

        var id: Int { person.id }
    }

    let year: Int
    let yearly_budget: Decimal
    let spent: Decimal
    let remaining: Decimal
    let over_budget: Bool
    let people: [PersonBudget]
}

enum SuggestionStatus: String, Encodable {
    case saved, dismissed
}

struct EventRecord: Decodable, Identifiable {
    struct Participant: Decodable, Identifiable {
        let id: Int
        let name: String
    }

    struct Guest: Decodable, Identifiable {
        let id: Int
        let receiver: Participant
        let status: InvitationStatus
    }

    let id: Int
    let title: String
    let starts_at: String
    let location: String?
    let description: String?
    let host: Participant?
    let invitations: [Guest]?

    var dateLabel: String {
        EventTime.date(from: starts_at)?.formatted(date: .abbreviated, time: .shortened) ?? starts_at
    }
}

enum InvitationStatus: String, Decodable {
    case pending, accepted, declined

    var label: String { rawValue.capitalized }
}

struct EventInvitation: Decodable, Identifiable {
    let id: Int
    let event: EventRecord
    let status: InvitationStatus
}

struct EventList: Decodable {
    let hosting: [EventRecord]
    let going: [EventRecord]
}

struct EventInput: Encodable {
    let title: String
    let starts_at: String
    let location: String
    let description: String
}

enum EventTime {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    static func key(for date: Date) -> String { formatter.string(from: date) }
    static func date(from key: String) -> Date? { formatter.date(from: key) }
}
