import Foundation

public struct AireaseFlight: Codable, Identifiable, Hashable {
    public var id: String { _id ?? "\(airlineCode ?? "")\(flightNumber ?? "")-\(departureTime ?? "")" }
    public let _id: String?
    public let airline: String?
    public let airlineCode: String?
    public let flightNumber: String?
    public let aircraftModel: String?
    public let departureAirportCode: String?
    public let arrivalAirportCode: String?
    public let departureTime: String?
    public let arrivalTime: String?
    public let durationMinutes: Int?
    public let stops: Int?
    public let price: Double?
    public let currency: String?
    public let cabin: String?

    enum CodingKeys: String, CodingKey {
        case _id = "id", airline, airlineCode, flightNumber, aircraftModel
        case departureAirportCode, arrivalAirportCode, departureTime, arrivalTime
        case durationMinutes, stops, price, currency, cabin
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let s = try? c.decodeIfPresent(String.self, forKey: ._id) { _id = s }
        else if let i = try? c.decodeIfPresent(Int.self, forKey: ._id) { _id = String(i) }
        else { _id = nil }
        airline = try? c.decodeIfPresent(String.self, forKey: .airline)
        airlineCode = try? c.decodeIfPresent(String.self, forKey: .airlineCode)
        flightNumber = try? c.decodeIfPresent(String.self, forKey: .flightNumber)
        aircraftModel = try? c.decodeIfPresent(String.self, forKey: .aircraftModel)
        departureAirportCode = try? c.decodeIfPresent(String.self, forKey: .departureAirportCode)
        arrivalAirportCode = try? c.decodeIfPresent(String.self, forKey: .arrivalAirportCode)
        departureTime = try? c.decodeIfPresent(String.self, forKey: .departureTime)
        arrivalTime = try? c.decodeIfPresent(String.self, forKey: .arrivalTime)
        durationMinutes = try? c.decodeIfPresent(Int.self, forKey: .durationMinutes)
        stops = try? c.decodeIfPresent(Int.self, forKey: .stops)
        price = try? c.decodeIfPresent(Double.self, forKey: .price)
        currency = try? c.decodeIfPresent(String.self, forKey: .currency)
        cabin = try? c.decodeIfPresent(String.self, forKey: .cabin)
    }

    public func encode(to encoder: Encoder) throws {}
}

/// AirEase responses sometimes wrap each entry in `{"flight": {...}}`. Decode tolerates both shapes.
public struct AireaseFlightEntry: Codable, Identifiable, Hashable {
    public var id: String { flight.id }
    public let flight: AireaseFlight

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let nested = try? c.decode(AireaseFlight.self, forKey: .flight) {
            flight = nested
        } else {
            flight = try AireaseFlight(from: decoder)
        }
    }
    public func encode(to encoder: Encoder) throws {}
    enum CodingKeys: String, CodingKey { case flight }
}

public struct AireaseSearchResponse: Codable {
    public let flights: [AireaseFlightEntry]?

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        flights = (try? c.decodeIfPresent([AireaseFlightEntry].self, forKey: .flights)) ?? []
    }
    public func encode(to encoder: Encoder) throws {}
    enum CodingKeys: String, CodingKey { case flights }
}
