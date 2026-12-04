import Foundation

struct UserProfile: Decodable {
    let name: String
    let hobbies: String?
    let additional_info: String?
}

struct UpcomingDate: Decodable {
    let name: String
    let date: String
    let kind: String?
    let personID: Int?

    enum CodingKeys: String, CodingKey {
        case name, date, kind
        case personID = "person_id"
    }

    var displayDate: String { OccasionDate.label(for: date) }
}

struct SpecialDay: Decodable, Identifiable {
    let id: Int
    let name: String
    let date: String
    let recurring: Bool
    let shared: Bool

    var displayDate: String { OccasionDate.label(for: date, recurring: recurring) }

    var isCurrentHoliday: Bool {
        shared && (recurring || date >= OccasionDate.today)
    }
}

enum OccasionDate {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static var today: String { formatter.string(from: .now) }

    static func key(for date: Date) -> String { formatter.string(from: date) }

    static func date(from key: String) -> Date? { formatter.date(from: key) }

    static func label(for isoDate: String, recurring: Bool = false) -> String {
        guard let date = formatter.date(from: isoDate) else { return isoDate }
        if recurring { return date.formatted(.dateTime.month(.abbreviated).day()) }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
    }
}
