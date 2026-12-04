import Foundation

struct EventsModel: Decodable, Identifiable {
    let kind: String
    let name: String
    let date: String
    let days_left: Int
    private let person_id: Int?
    private let special_day_id: Int?
    private let event_id: Int?

    var id: String { "\(kind)-\(person_id ?? special_day_id ?? event_id ?? 0)" }

    private static let dateParser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    var formattedDate: String {
        Self.dateParser.date(from: date)?.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()) ?? date
    }
}
