import Foundation

/// A cached Google-Maps place around a resort. Despite the name it is used for
/// both hotels and restaurants (`category`); the backend sends the same shape.
public struct Hotel: Codable, Identifiable, Hashable {
    public var id: String { _id ?? "\(resort_id)-\(position)-\(name)" }
    public let _id: String?
    public let resort_id: String
    public let name: String
    public let address: String
    public let rating: Double
    public let reviews: Int
    public let place_id: String
    public let latitude: Double
    public let longitude: Double
    public let image_url: String
    public let gmaps_url: String
    public let price: String
    public let type: String
    public let position: Int
    public let distance_km: Double
    /// Official website and phone as listed on Google Maps; "" when not listed.
    public let website: String
    public let phone: String
    /// "hotel" or "restaurant".
    public let category: String

    public var isRestaurant: Bool { category == "restaurant" }

    enum CodingKeys: String, CodingKey {
        case _id = "id", resort_id, name, address, rating, reviews, place_id
        case latitude, longitude, image_url, gmaps_url, price, type, position, distance_km
        case website, phone, category
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // id may be Int (Postgres serial) or String or null
        if let intId = try? c.decodeIfPresent(Int.self, forKey: ._id) {
            _id = String(intId)
        } else {
            _id = try c.decodeIfPresent(String.self, forKey: ._id)
        }
        resort_id = try c.decode(String.self, forKey: .resort_id)
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        address = (try? c.decode(String.self, forKey: .address)) ?? ""
        rating = (try? c.decode(Double.self, forKey: .rating)) ?? 0
        reviews = (try? c.decode(Int.self, forKey: .reviews)) ?? 0
        place_id = (try? c.decode(String.self, forKey: .place_id)) ?? ""
        latitude = (try? c.decode(Double.self, forKey: .latitude)) ?? 0
        longitude = (try? c.decode(Double.self, forKey: .longitude)) ?? 0
        image_url = (try? c.decode(String.self, forKey: .image_url)) ?? ""
        gmaps_url = (try? c.decode(String.self, forKey: .gmaps_url)) ?? ""
        price = (try? c.decode(String.self, forKey: .price)) ?? ""
        type = (try? c.decode(String.self, forKey: .type)) ?? ""
        position = (try? c.decode(Int.self, forKey: .position)) ?? 0
        distance_km = (try? c.decode(Double.self, forKey: .distance_km)) ?? 0
        website = (try? c.decode(String.self, forKey: .website)) ?? ""
        phone = (try? c.decode(String.self, forKey: .phone)) ?? ""
        category = (try? c.decode(String.self, forKey: .category)) ?? "hotel"
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(_id, forKey: ._id)
        try c.encode(resort_id, forKey: .resort_id)
        try c.encode(name, forKey: .name)
        try c.encode(address, forKey: .address)
        try c.encode(rating, forKey: .rating)
        try c.encode(reviews, forKey: .reviews)
        try c.encode(place_id, forKey: .place_id)
        try c.encode(latitude, forKey: .latitude)
        try c.encode(longitude, forKey: .longitude)
        try c.encode(image_url, forKey: .image_url)
        try c.encode(gmaps_url, forKey: .gmaps_url)
        try c.encode(price, forKey: .price)
        try c.encode(type, forKey: .type)
        try c.encode(position, forKey: .position)
        try c.encode(distance_km, forKey: .distance_km)
        try c.encode(website, forKey: .website)
        try c.encode(phone, forKey: .phone)
        try c.encode(category, forKey: .category)
    }
}

public struct HotelsResponse: Codable {
    public let resort_id: String
    public let count: Int
    public let hotels: [Hotel]
    public let next_start: Int?
}

/// `GET /api/places/{resort_id}` — every cached hotel and restaurant near a resort.
/// Only the top few of each kind, which are the ones the backend stores.
public struct PlacesResponse: Codable {
    public let resort_id: String
    public let hotels: [Hotel]
    public let restaurants: [Hotel]
    /// Per kind ("hotels" / "restaurants"): can "Load more" find further places?
    public let has_more: [String: Bool]?
}

/// `GET /api/places/{resort_id}/more` — the next places of one kind, looked up
/// live by the backend from a wider area each time.
public struct PlacesMoreResponse: Codable {
    public let places: [Hotel]
    public let next_offset: Int?
    public let has_more: Bool?
    /// True when the live look-up could not run right now (try again later).
    public let limited: Bool?
}
