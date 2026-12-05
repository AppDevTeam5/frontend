import Foundation

struct WishlistModel: Decodable {
    var items: [Item] = []

    struct Item: Decodable, Identifiable {
        let id: Int
        let name: String
        let url: String?
        let price: Decimal?
        let note: String?
        let claim: String?
        let imageURL: String?

        enum CodingKeys: String, CodingKey {
            case id, name, url, price, note, claim
            case imageURL = "image_url"
        }

        var productURL: URL? { WishlistModel.webURL(url) }
    }

    static func photoURL(_ value: String?) -> URL? {
        guard let value, value.utf8.count <= 2048, !value.contains(where: \.isWhitespace),
              let url = webURL(value), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    static func webURL(_ value: String?) -> URL? {
        guard let value,
              let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil else { return nil }
        return components.url
    }

    static func price(from text: String, locale: Locale = .current) -> Decimal? {
        let parts = text.components(separatedBy: locale.decimalSeparator ?? ".")
        let digits = parts.joined()
        guard parts.count <= 2, !digits.isEmpty,
              digits.unicodeScalars.allSatisfy(CharacterSet.decimalDigits.contains) else { return nil }
        return Decimal(string: text, locale: locale)
    }
}
