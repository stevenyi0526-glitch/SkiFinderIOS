import Foundation

public struct Favorite: Codable, Identifiable, Hashable {
    public let id: String
    public var user_id: String
    public var resort_id: String
    public var created_date: String
}

public struct FavoriteCreate: Codable {
    public var resort_id: String
}

public struct Itinerary: Codable, Identifiable, Hashable {
    public let id: String
    public var user_id: String
    public var title: String
    public var description: String
    public var start_date: String
    public var end_date: String
    public var status: String
    public var resorts: [JSONValue]
    public var created_date: String

    public struct ResortEntry: Codable, Hashable, Identifiable {
        public var resort_id: String
        public var resort_name: String
        public var days: Int
        public var id: String { resort_id }
    }

    public var resortEntries: [ResortEntry] {
        resorts.compactMap { v in
            guard let obj = v.objectValue,
                  let rid = obj["resort_id"]?.stringValue,
                  let rname = obj["resort_name"]?.stringValue else { return nil }
            let days = obj["days"]?.intValue ?? 1
            return ResortEntry(resort_id: rid, resort_name: rname, days: days)
        }
    }
}

public struct ItineraryWrite: Codable {
    public var title: String
    public var description: String
    public var start_date: String
    public var end_date: String
    public var status: String
    public var resorts: [JSONValue]
}

public struct FeedbackCreate: Codable {
    public var feedback_type: String
    public var title: String
    public var description: String
    public var email: String
}

public struct FeedbackOut: Codable, Identifiable {
    public let id: String
    public var feedback_type: String
    public var title: String
    public var description: String
    public var email: String
    public var created_date: String
}

public struct WeatherData: Codable, Hashable {
    public var temperature: Double?
    public var conditions: String
    public var snowfall: Double?
    public var windSpeed: Double?
    public var humidity: Double?
    public var uvIndex: Double?
    public var dailySnowfall: Double?
    public var lastUpdated: String?
}

public struct WeatherResponse: Codable {
    public var data: WeatherData
}

public struct UserAccount: Codable, Identifiable {
    public let id: String
    public var email: String
    public var name: String
    public var language: String
    public var role: String
    public var is_anonymous: Int
    public var created_at: String

    public var isGuest: Bool { is_anonymous != 0 }
}

public struct AuthTokenResponse: Codable {
    public var access_token: String
    public var token_type: String?
    public var user_id: String
}

public struct AnonymousTokenResponse: Codable {
    public var access_token: String
    public var user_id: String
    public var email: String
    public var password: String
}
