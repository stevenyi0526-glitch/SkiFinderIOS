import SwiftUI
import MapKit

/// Hotels and restaurants around a resort, as pins on a map (mirrors the web's
/// NearbyPlaces).
///
/// - Starts with the few places the backend stores (`GET /api/places/{id}`);
///   "Load more" fetches 10 further ones live (`GET /api/places/{id}/more`),
///   each time from a wider area, and the map zooms out to fit them.
/// - Tapping a pin — the touch equivalent of the web's hover — shows a card
///   with the place's official website and phone. Tapping the card opens the
///   website, or Google Maps when the place has none.
/// - The "Show" menu puts a figure on every pin: its stars, its number of
///   reviews or its price (nothing by default).
struct NearbyPlaces: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager
    @Environment(\.openURL) private var openURL
    @State private var hotels: [Hotel] = []
    @State private var restaurants: [Hotel] = []
    @State private var moreHotels = false
    @State private var moreRestaurants = false
    @State private var loading = true
    @State private var hasLoaded = false
    @State private var error: String?
    @State private var loadingMore = false
    @State private var notice: String?
    @State private var filter: Filter = .all
    @State private var selectedID: String?
    @State private var show: PinLabel = .none
    @State private var camera: MapCameraPosition = .automatic

    /// Places added per "Load more" tap.
    static let moreCount = 10

    enum Filter: Hashable { case all, hotel, restaurant }

    /// What each pin displays next to its symbol.
    enum PinLabel: String, CaseIterable, Identifiable {
        case none, stars, reviews, price
        var id: String { rawValue }
        var localeKey: String {
            switch self {
            case .none: return "places.showNone"
            case .stars: return "hotels.sortStars"
            case .reviews: return "hotels.sortRating"
            case .price: return "hotels.sortPrice"
            }
        }

        /// The text for one place; "" when the place has no such figure.
        func text(for place: Hotel) -> String {
            switch self {
            case .none: return ""
            case .stars: return place.rating > 0 ? String(format: "★ %.1f", place.rating) : ""
            case .reviews:
                guard place.reviews > 0 else { return "" }
                if place.reviews < 1000 { return "\(place.reviews)" }
                let k = Double(place.reviews) / 1000
                return place.reviews >= 10_000 ? String(format: "%.0fk", k) : String(format: "%.1fk", k).replacingOccurrences(of: ".0k", with: "k")
            case .price: return String(place.price.prefix(12))
            }
        }
    }

    private var visible: [Hotel] {
        switch filter {
        case .all: return hotels + restaurants
        case .hotel: return hotels
        case .restaurant: return restaurants
        }
    }

    private var selected: Hotel? {
        guard let id = selectedID else { return nil }
        return visible.first { $0.id == id }
    }

    private var canLoadMore: Bool {
        switch filter {
        case .all: return moreHotels || moreRestaurants
        case .hotel: return moreHotels
        case .restaurant: return moreRestaurants
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(.pink)
                    .padding(8)
                    .background(.pink.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(language.t("places.title")).font(.headline)
                    Text(language.t("places.subtitle"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if loading {
                HStack {
                    ProgressView()
                    Text(language.t("places.loading")).foregroundStyle(.secondary).font(.subheadline)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 20)
            } else if let e = error {
                Text(e).font(.caption).foregroundStyle(.red)
                    .padding(10)
                    .background(.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
            } else if hotels.isEmpty && restaurants.isEmpty {
                emptyState
            } else {
                filterBar
                controlBar
                map
                if let pick = selected {
                    PlaceDetailCard(place: pick,
                                    onOpen: { openURL(pick.primaryURL) },
                                    onClose: { selectedID = nil })
                } else {
                    Text(notice ?? language.t("places.tapHint"))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        // Load once per screen. `.task` re-fires when this view reappears after
        // a pushed child (e.g. a related resort) is popped — reloading collapsed
        // the section to a spinner, which shrank the page and made
        // NavigationStack's restored scroll offset land here.
        .task {
            guard !hasLoaded else { return }
            hasLoaded = true
            await load()
        }
        .onChange(of: filter) { _, _ in
            notice = nil
            if selected == nil { selectedID = nil }
            withAnimation { camera = .region(region(fitting: visible)) }
        }
    }

    // MARK: - Pieces

    private var filterBar: some View {
        Picker("", selection: $filter) {
            Text(language.t("places.all")).tag(Filter.all)
            Text(language.t("places.hotels")).tag(Filter.hotel)
            Text(language.t("places.restaurants")).tag(Filter.restaurant)
        }
        .pickerStyle(.segmented)
    }

    /// "Load more" on the left, the "show on pins" menu on the right.
    private var controlBar: some View {
        HStack(spacing: 8) {
            Button {
                Task { await loadMore() }
            } label: {
                HStack(spacing: 4) {
                    if loadingMore {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "plus").font(.caption2.bold())
                    }
                    Text(language.t(canLoadMore ? "places.loadMore" : "places.noMore"))
                        .font(.caption.bold()).lineLimit(1)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Color(.tertiarySystemFill), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canLoadMore || loadingMore)
            .opacity(canLoadMore ? 1 : 0.5)

            Spacer(minLength: 4)

            Image(systemName: "tag")
                .font(.caption2).foregroundStyle(.secondary)
            Text(language.t("places.showLabel"))
                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Menu {
                ForEach(PinLabel.allCases) { option in
                    Button(language.t(option.localeKey)) { show = option }
                }
            } label: {
                HStack(spacing: 2) {
                    Text(language.t(show.localeKey)).font(.caption.bold()).lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                .background(Color(.tertiarySystemFill), in: Capsule())
            }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            Annotation(resort.name, coordinate: resortCoordinate, anchor: .center) {
                Image(systemName: "mountain.2.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .padding(6)
                    .background(Color(.label), in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .allowsHitTesting(false)
            }
            ForEach(visible) { place in
                Annotation(place.name,
                           coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
                           anchor: .center) {
                    PlacePin(place: place, label: show.text(for: place), isSelected: place.id == selectedID)
                        .onTapGesture {
                            notice = nil
                            selectedID = (selectedID == place.id) ? nil : place.id
                        }
                }
                .annotationTitles(.hidden)
            }
        }
        .frame(height: 340)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        // Recreate the map when the app language changes so MapKit labels follow it.
        .id(language.current)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(language.t("places.empty"))
                .font(.subheadline).foregroundStyle(.secondary)
            if let url = searchURL {
                Link(destination: url) {
                    Label(language.t("places.searchMaps"), systemImage: "arrow.up.forward.square")
                        .font(.subheadline.bold())
                }
            }
        }
        .frame(maxWidth: .infinity).padding(.vertical, 20)
    }

    // MARK: - Map geometry

    private var resortCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: resort.latitude, longitude: resort.longitude)
    }

    /// The smallest region showing the resort and every given place, with a margin.
    private func region(fitting places: [Hotel]) -> MKCoordinateRegion {
        let lats = [resort.latitude] + places.map(\.latitude)
        let lons = [resort.longitude] + places.map(\.longitude)
        let minLat = lats.min() ?? resort.latitude, maxLat = lats.max() ?? resort.latitude
        let minLon = lons.min() ?? resort.longitude, maxLon = lons.max() ?? resort.longitude
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.4, 0.01),
                                   longitudeDelta: max((maxLon - minLon) * 1.4, 0.01)))
    }

    private var searchURL: URL? {
        let q = "hotels and restaurants near \(resort.name)"
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? ""
        return URL(string: "https://www.google.com/maps/search/\(q)")
    }

    // MARK: - Loading

    private func load() async {
        loading = true; defer { loading = false }
        do {
            let resp = try await API.Places.list(resortId: resort.id)
            hotels = resp.hotels
            restaurants = resp.restaurants
            moreHotels = resp.has_more?["hotels"] ?? false
            moreRestaurants = resp.has_more?["restaurants"] ?? false
            camera = .region(region(fitting: resp.hotels + resp.restaurants))
        } catch is CancellationError {
            // .task was cancelled (screen covered mid-load): clear the flag so
            // the next appearance retries cleanly instead of pinning an error.
            hasLoaded = false
        } catch let e as URLError where e.code == .cancelled {
            hasLoaded = false
        } catch let e as APIError {
            self.error = e.errorDescription
        } catch {
            self.error = error.localizedDescription
        }
    }

    /// Ten more places for the current filter (five of each kind under "All"),
    /// then zoom out to show them.
    private func loadMore() async {
        guard !loadingMore else { return }
        let wantHotels = filter != .restaurant && moreHotels
        let wantRestaurants = filter != .hotel && moreRestaurants
        guard wantHotels || wantRestaurants else { return }
        loadingMore = true; defer { loadingMore = false }
        notice = nil
        let each = (wantHotels && wantRestaurants) ? Self.moreCount / 2 : Self.moreCount
        async let hotelPage = wantHotels ? fetchMore(kind: "hotels", have: hotels, limit: each) : nil
        async let restaurantPage = wantRestaurants ? fetchMore(kind: "restaurants", have: restaurants, limit: each) : nil
        let (h, r) = await (hotelPage, restaurantPage)
        var added = 0
        var limited = false
        if wantHotels {
            if let h { hotels += h.fresh; moreHotels = h.more; added += h.fresh.count; limited = limited || h.limited }
            else { limited = true }
        }
        if wantRestaurants {
            if let r { restaurants += r.fresh; moreRestaurants = r.more; added += r.fresh.count; limited = limited || r.limited }
            else { limited = true }
        }
        if added == 0 {
            selectedID = nil
            notice = language.t(limited ? "places.moreUnavailable" : "places.noMore")
        } else {
            withAnimation { camera = .region(region(fitting: visible)) }
        }
    }

    /// One "more" page of a kind, minus anything already on the map. `nil` when the request failed.
    private func fetchMore(kind: String, have: [Hotel], limit: Int) async -> (fresh: [Hotel], more: Bool, limited: Bool)? {
        guard let resp = try? await API.Places.more(resortId: resort.id, kind: kind, offset: have.count, limit: limit) else {
            return nil
        }
        let known = Set(have.map(\.id)).union(have.map(\.place_id).filter { !$0.isEmpty })
        let fresh = resp.places.filter { !known.contains($0.id) && ($0.place_id.isEmpty || !known.contains($0.place_id)) }
        let limited = resp.limited ?? false
        return (fresh, (resp.has_more ?? false) && !(limited && fresh.isEmpty), limited)
    }
}

// MARK: - Place helpers

private extension Hotel {
    var kindColor: Color { isRestaurant ? .orange : .pink }
    var kindSymbol: String { isRestaurant ? "fork.knife" : "bed.double.fill" }

    var websiteURL: URL? {
        guard website.hasPrefix("http://") || website.hasPrefix("https://") else { return nil }
        return URL(string: website)
    }

    /// "https://www.hilton.com/en/hotels/…" -> "hilton.com"
    var websiteHost: String {
        let host = websiteURL?.host ?? ""
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    var phoneURL: URL? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        return digits.count >= 5 ? URL(string: "tel:\(digits)") : nil
    }

    var mapsURL: URL {
        // Coordinates + name open reliably in the Google Maps app.
        if latitude != 0 && longitude != 0 {
            let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            if let u = URL(string: "https://maps.google.com/maps?q=\(q)&ll=\(latitude),\(longitude)") { return u }
        }
        if !gmaps_url.isEmpty, let u = URL(string: gmaps_url) { return u }
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return URL(string: "https://www.google.com/maps/search/?api=1&query=\(q)")!
    }

    /// Where a tap on the place leads: its official website, or Google Maps when it has none.
    var primaryURL: URL { websiteURL ?? mapsURL }

    var distanceLabel: String {
        distance_km < 1
            ? "\(Int((distance_km * 1000).rounded())) m"
            : String(format: "%.1f km", distance_km)
    }
}

/// A map pin: coloured disc with the kind's symbol and, when `label` is not
/// empty, a small tag (stars, review count or price).
private struct PlacePin: View {
    let place: Hotel
    let label: String
    let isSelected: Bool

    var body: some View {
        Image(systemName: place.kindSymbol)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(place.kindColor, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
            .overlay(alignment: .top) {
                if !label.isEmpty {
                    Text(label)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 5)
                        .frame(height: 16)
                        .background(.white, in: Capsule())
                        .overlay(Capsule().stroke(place.kindColor, lineWidth: 1))
                        // sits above the disc, leaning right, so the symbol stays visible
                        .alignmentGuide(HorizontalAlignment.center) { $0[.leading] + 4 }
                        .offset(y: -10)
                }
            }
            .scaleEffect(isSelected ? 1.3 : 1)
            .animation(.easeOut(duration: 0.15), value: isSelected)
            // A comfortable touch target around the 30 pt disc.
            .padding(6)
            .contentShape(Circle())
    }
}

/// Shown under the map for the pin the user tapped. Tapping the card itself
/// opens the place (website, or Google Maps when it has none).
private struct PlaceDetailCard: View {
    let place: Hotel
    let onOpen: () -> Void
    let onClose: () -> Void
    @EnvironmentObject var language: LanguageManager

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: place.kindSymbol)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(place.kindColor, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name).font(.subheadline.bold())
                    let detail = [place.type, place.price].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !detail.isEmpty {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                if place.rating > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").foregroundStyle(.yellow).font(.caption2)
                        Text(String(format: "%.1f", place.rating)).font(.caption.bold())
                        if place.reviews > 0 {
                            Text("(\(place.reviews))").foregroundStyle(.secondary).font(.caption2)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                if place.distance_km > 0 {
                    Text(String(format: language.t("places.fromResort"), place.distanceLabel))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            if !place.address.isEmpty {
                Text(place.address).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            Divider()
            VStack(alignment: .leading, spacing: 7) {
                if let url = place.websiteURL {
                    Link(destination: url) {
                        row("globe", "\(language.t("places.website")) · \(place.websiteHost)")
                    }
                }
                if let tel = place.phoneURL {
                    Link(destination: tel) { row("phone.fill", place.phone) }
                }
                if place.websiteURL == nil && place.phoneURL == nil {
                    Text(language.t("places.noContact"))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Link(destination: place.mapsURL) {
                    row("map.fill", language.t("places.openMaps"))
                }
            }
            HStack(spacing: 4) {
                Image(systemName: "arrow.up.forward.square").font(.caption2)
                Text(language.t(place.websiteURL != nil ? "places.clickWebsite" : "places.clickMaps")).font(.caption2)
            }
            .foregroundStyle(.tertiary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(place.kindColor.opacity(0.6), lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture(perform: onOpen)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.caption).frame(width: 16)
            Text(text).font(.caption.weight(.semibold)).lineLimit(1).truncationMode(.middle)
        }
    }
}
