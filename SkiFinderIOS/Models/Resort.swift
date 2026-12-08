import Foundation

public struct Resort: Codable, Identifiable, Hashable {
    public let id: String
    public var name: String
    public var location: String
    public var country: String
    public var rating: Double
    public var price_range: String
    public var image_url: String
    public var description: String
    /// Traditional-Chinese description served by the backend (may be absent on
    /// some payloads, hence optional). Shown in zh-TW mode; see `localizedDescription`.
    public var description_zh: String?
    public var elevation_peak: Int
    public var elevation_base: Int
    public var annual_snowfall: Int
    public var skiable_terrain: Int
    public var total_runs: Int
    public var beginner_runs: Int
    public var intermediate_runs: Int
    public var advanced_runs: Int
    public var lifts: Int
    public var best_for: [JSONValue]
    public var amenities: [JSONValue]
    public var website: String
    public var booking_url: String
    public var latitude: Double
    public var longitude: Double
    public var timezone: String
    public var airport_code: String
    public var airport_name: String
    public var airport_latitude: Double
    public var airport_longitude: Double

    public var bestForList: [String] { best_for.asStringList }
    public var amenitiesList: [String] { amenities.asStringList }

    /// Description in the app's language — the Traditional-Chinese translation in
    /// zh-TW mode (when present), otherwise the English original. Mirrors the web
    /// client, which shows `description_zh` in Chinese mode.
    public func localizedDescription(_ language: Language) -> String {
        if language == .zhTW, let zh = description_zh, !zh.isEmpty { return zh }
        return description
    }
}

public struct SubResort: Codable, Identifiable, Hashable {
    public let id: String
    public var parent_resort_id: String
    public var name: String
    public var description: String
    public var image_url: String
    public var elevation_peak: Int
    public var total_runs: Int
    public var highlights: [JSONValue]

    public var highlightList: [String] { highlights.asStringList }
}
