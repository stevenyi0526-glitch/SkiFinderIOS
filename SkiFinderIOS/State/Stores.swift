import Foundation
import SwiftUI

@MainActor
public final class ResortStore: ObservableObject {
    @Published public var resorts: [Resort] = []
    @Published public var isLoading = false
    @Published public var error: String?

    public func loadAll() async {
        isLoading = true; error = nil
        do {
            let list = try await API.Resorts.list(sort: "-rating", limit: 100)
            // Dedupe by id, keeping first occurrence — duplicate ids from the
            // API would give SwiftUI ForEach colliding identities (undefined
            // diffing: taps/toggles land on the wrong row).
            var seen = Set<String>()
            self.resorts = list.filter { seen.insert($0.id).inserted }
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }

    public func resort(id: String) -> Resort? { resorts.first(where: { $0.id == id }) }
}

@MainActor
public final class FavoriteStore: ObservableObject {
    @Published public var favorites: [Favorite] = []
    @Published public var isLoading = false

    public func refresh() async {
        isLoading = true
        do { self.favorites = try await API.Favorites.list() } catch { print("favorites: \(error)") }
        isLoading = false
    }

    /// Drop the in-memory list immediately — used when the signed-in account
    /// changes (login/logout) so a previous account's favorites never linger.
    public func clear() { favorites = [] }

    public func contains(_ resortId: String) -> Bool {
        favorites.contains { $0.resort_id == resortId }
    }

    public func toggle(_ resortId: String) async {
        try? await toggleThrowing(resortId)
    }

    /// Throwing variant so callers can surface failures (e.g. a network error
    /// when offline) instead of the tap silently doing nothing.
    public func toggleThrowing(_ resortId: String) async throws {
        if let existing = favorites.first(where: { $0.resort_id == resortId }) {
            try await API.Favorites.delete(id: existing.id)
            favorites.removeAll { $0.id == existing.id }
        } else {
            let fav = try await API.Favorites.create(resortId: resortId)
            if !favorites.contains(where: { $0.id == fav.id }) {
                favorites.append(fav)
            }
        }
    }
}

@MainActor
public final class ItineraryStore: ObservableObject {
    @Published public var itineraries: [Itinerary] = []
    @Published public var isLoading = false

    public func refresh() async {
        isLoading = true
        do { self.itineraries = try await API.Itineraries.list() } catch { print("itineraries: \(error)") }
        isLoading = false
    }

    /// Drop the in-memory list immediately on account change (login/logout).
    public func clear() { itineraries = [] }

    public func create(_ body: ItineraryWrite) async {
        try? await createThrowing(body)
    }

    public func update(id: String, _ body: ItineraryWrite) async {
        try? await updateThrowing(id: id, body)
    }

    /// Throwing variants so the form can surface failures (network error,
    /// server validation, editing a deleted record) instead of silently
    /// pretending the save succeeded.
    public func createThrowing(_ body: ItineraryWrite) async throws {
        let new = try await API.Itineraries.create(body)
        itineraries.insert(new, at: 0)
    }

    public func updateThrowing(id: String, _ body: ItineraryWrite) async throws {
        let updated = try await API.Itineraries.update(id: id, body)
        if let idx = itineraries.firstIndex(where: { $0.id == id }) {
            itineraries[idx] = updated
        }
    }

    public func delete(id: String) async {
        do {
            try await API.Itineraries.delete(id: id)
            itineraries.removeAll { $0.id == id }
        } catch { print("delete itin: \(error)") }
    }
}
