import Foundation

struct UserProfile: Decodable {
    let name: String
    let hobbies: String?
    let additional_info: String?
}

struct UpcomingDate: Decodable {
    let name: String
    let date: String

    var displayDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: date)?.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) ?? date
    }
}

struct SpecialDay: Decodable, Identifiable {
    let id: Int
    let name: String
    let date: String
    let recurring: Bool
    let shared: Bool
}
