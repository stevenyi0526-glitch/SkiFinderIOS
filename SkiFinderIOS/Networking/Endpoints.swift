import Foundation

/// Strongly-typed wrappers around backend endpoints.
public enum API {

    // MARK: - Resorts
    public enum Resorts {
        public static func list(sort: String? = nil, limit: Int? = nil, location: String? = nil) async throws -> [Resort] {
            try await APIClient.shared.request(
                "/api/resorts",
                query: ["sort": sort, "limit": limit.map { String($0) }, "location": location]
            )
        }
        public static func get(_ id: String) async throws -> Resort {
            try await APIClient.shared.request("/api/resorts/\(id)")
        }
        public static func subResorts(parent: String) async throws -> [SubResort] {
            try await APIClient.shared.request("/api/resorts/\(parent)/sub")
        }
        public static func allSubResorts() async throws -> [SubResort] {
            try await APIClient.shared.request("/api/resorts/sub/all")
        }
    }

    // MARK: - Favorites
    public enum Favorites {
        public static func list() async throws -> [Favorite] {
            try await APIClient.shared.request("/api/favorites")
        }
        public static func create(resortId: String) async throws -> Favorite {
            let body = try FavoriteCreate(resort_id: resortId).encodedAsJSON()
            return try await APIClient.shared.request("/api/favorites", method: "POST", body: body)
        }
        public static func delete(id: String) async throws {
            try await APIClient.shared.requestVoid("/api/favorites/\(id)", method: "DELETE")
        }
    }

    // MARK: - Account
    public enum Account {
        /// Permanently delete the authenticated user's account and personal data.
        public static func delete() async throws {
            try await APIClient.shared.requestVoid("/api/account", method: "DELETE")
        }
    }

    // MARK: - Itineraries
    public enum Itineraries {
        public static func list() async throws -> [Itinerary] {
            try await APIClient.shared.request("/api/itineraries")
        }
        public static func create(_ body: ItineraryWrite) async throws -> Itinerary {
            try await APIClient.shared.request("/api/itineraries", method: "POST", body: try body.encodedAsJSON())
        }
        public static func update(id: String, _ body: ItineraryWrite) async throws -> Itinerary {
            try await APIClient.shared.request("/api/itineraries/\(id)", method: "PATCH", body: try body.encodedAsJSON())
        }
        public static func delete(id: String) async throws {
            try await APIClient.shared.requestVoid("/api/itineraries/\(id)", method: "DELETE")
        }
    }

    // MARK: - Feedback
    public enum Feedback {
        public static func create(_ body: FeedbackCreate) async throws -> FeedbackOut {
            try await APIClient.shared.request("/api/feedback", method: "POST", body: try body.encodedAsJSON())
        }
    }

    // MARK: - Weather
    public enum Weather {
        public static func get(resortId: String) async throws -> WeatherResponse {
            try await APIClient.shared.request("/api/weather/\(resortId)")
        }
    }

    // MARK: - Hotels
    public enum Hotels {
        public static func list(resortId: String) async throws -> HotelsResponse {
            try await APIClient.shared.request("/api/hotels/\(resortId)", authenticated: false)
        }
        public static func more(resortId: String, start: Int) async throws -> HotelsResponse {
            try await APIClient.shared.request(
                "/api/hotels/\(resortId)/more",
                query: ["start": String(start)], authenticated: false
            )
        }
    }

    // MARK: - Places (hotels + restaurants for the resort map)
    public enum Places {
        public static func list(resortId: String) async throws -> PlacesResponse {
            try await APIClient.shared.request("/api/places/\(resortId)", authenticated: false)
        }
        /// `kind` is "hotels" or "restaurants"; `offset` is how many of that kind are already shown.
        public static func more(resortId: String, kind: String, offset: Int, limit: Int) async throws -> PlacesMoreResponse {
            try await APIClient.shared.request(
                "/api/places/\(resortId)/more",
                query: ["kind": kind, "offset": String(offset), "limit": String(limit)], authenticated: false
            )
        }
    }

    // MARK: - AirEase
    public enum Airease {
        public static func search(
            departureCode: String,
            arrivalCode: String,
            date: String,
            cabin: String,
            adults: Int,
            children: Int,
            currency: String = "USD"
        ) async throws -> AireaseSearchResponse {
            try await APIClient.shared.request(
                "/api/airease/search",
                query: [
                    "departure_code": departureCode.uppercased(),
                    "arrival_code": arrivalCode.uppercased(),
                    "date": date,
                    "cabin": cabin,
                    "adults": String(adults),
                    "children": String(children),
                    "currency": currency.uppercased(),
                ],
                authenticated: false
            )
        }
    }

    // MARK: - LLM
    public enum LLM {
        public static func invoke(prompt: String, schema: [String: Any]? = nil) async throws -> [String: JSONValue] {
            var dict: [String: Any] = ["prompt": prompt]
            if let schema { dict["response_json_schema"] = schema }
            let data = try JSONSerialization.data(withJSONObject: dict)
            return try await APIClient.shared.request("/api/llm/invoke", method: "POST", body: data)
        }
    }
}
