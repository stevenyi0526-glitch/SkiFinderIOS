import SwiftUI
import MapKit

/// Web's Explore3D uses CesiumJS for a 3D globe. On iOS we replicate the
/// experience with an interactive MapKit globe view + filters + side panel.
struct Explore3DView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore

    @State private var search = ""
    @State private var country = "all"
    @State private var selected: Resort?
    @State private var showAirports = true
    @State private var is3D = true
    @FocusState private var searchFocused: Bool
    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 30, longitude: 20),
                           span: MKCoordinateSpan(latitudeDelta: 90, longitudeDelta: 120))
    )

    var countries: [String] {
        Array(Set(resortStore.resorts.map { $0.country })).sorted()
    }

    var filtered: [Resort] {
        let q = search.lowercased()
        return resortStore.resorts.filter { r in
            guard country == "all" || r.country == country else { return false }
            guard !q.isEmpty else { return true }
            return r.name.lowercased().contains(q)
                || r.location.lowercased().contains(q)
                || r.country.lowercased().contains(q)
                || r.airport_code.lowercased().contains(q)      // e.g. "RNO"
                || r.airport_name.lowercased().contains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Filters bar
            VStack(spacing: 8) {
                // Search row — with a one-tap clear button (matches Explore).
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(language.t("explore3d.searchPlaceholder"), text: $search)
                        .focused($searchFocused)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(8).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

                // Country + 2D/3D on their own row so the longer English labels
                // don't wrap/overflow into the search bar above.
                HStack(spacing: 8) {
                    Picker("Country", selection: $country) {
                        Text(language.t("explore3d.allCountries")).tag("all")
                        ForEach(countries, id: \.self) { Text(language.term($0)).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .lineLimit(1)
                    Spacer(minLength: 8)
                    Picker("", selection: $is3D) {
                        Text("3D").tag(true)
                        Text("2D").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 88)
                }

                // Airports toggle + reset view.
                HStack {
                    Toggle(language.t("explore3d.airports"), isOn: $showAirports)
                        .toggleStyle(.button)
                        .font(.caption)
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.6)) {
                            cameraPosition = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 30, longitude: 20),
                                                                        span: MKCoordinateSpan(latitudeDelta: 90, longitudeDelta: 120)))
                        }
                        selected = nil
                    } label: {
                        Label(language.t("explore3d.reset"), systemImage: "arrow.counterclockwise")
                            .font(.caption)
                    }
                }
                Text("\(filtered.count) / \(resortStore.resorts.count) \(language.t("explore3d.resorts"))")
                    .font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(10)

            // Map
            Map(position: $cameraPosition, selection: Binding(get: { selected?.id }, set: { id in
                self.selected = filtered.first(where: { $0.id == id })
            })) {
                ForEach(filtered) { r in
                    Marker(r.name, systemImage: "mountain.2.fill",
                           coordinate: CLLocationCoordinate2D(latitude: r.latitude, longitude: r.longitude))
                        .tint(Color.terracotta)
                        .tag(r.id)
                }
                if showAirports {
                    ForEach(filtered.filter { $0.airport_latitude != 0 || $0.airport_longitude != 0 }) { r in
                        Marker("✈ \(r.airport_code)",
                               coordinate: CLLocationCoordinate2D(latitude: r.airport_latitude, longitude: r.airport_longitude))
                            .tint(.cyan)
                    }
                }
            }
            .mapStyle(is3D ? .hybrid(elevation: .realistic) : .standard(elevation: .flat))
            // Recreate the map when the app language changes so MapKit place
            // labels are rendered in the selected language (see LanguageManager).
            .id(language.current)
            // A tap anywhere on the map dismisses the search keyboard (runs
            // alongside the map's own pan/zoom/selection gestures).
            .simultaneousGesture(TapGesture().onEnded { searchFocused = false })
            .frame(maxHeight: .infinity)

            // Selected panel
            if let s = selected {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(s.name).font(.headline)
                        Spacer()
                        Button { selected = nil } label: { Image(systemName: "xmark") }
                    }
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.circle.fill").foregroundStyle(.secondary)
                        Text("\(s.location), \(s.country)").font(.caption).foregroundStyle(.secondary)
                    }
                    HStack {
                        StarRating(rating: s.rating)
                        if !s.price_range.isEmpty { PriceBadge(priceRange: s.price_range) }
                        Spacer()
                    }
                    NavigationLink(value: AppRoute.resortDetail(id: s.id)) {
                        Text(language.t("explore3d.viewDetails")).font(.caption.bold())
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 10)).foregroundStyle(.white)
                    }
                }
                .padding(12)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(10)
            } else {
                Text(language.t("explore3d.empty"))
                    .font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).padding(8)
                    .contentShape(Rectangle())
                    .onTapGesture { searchFocused = false }
            }
        }
        .navigationTitle(language.t("explore3d.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(language.t("common.done")) { searchFocused = false }
            }
        }
        // Auto-locate the globe when the filters narrow the resort set: switching
        // country flies to that country, and a search flies to the match(es).
        .onChange(of: country) { _, _ in
            selected = nil
            focusOnFiltered()
        }
        .onChange(of: search) { _, _ in focusOnFiltered() }
    }

    /// Fly the camera to enclose the currently filtered resorts (a single match
    /// zooms in on it; several frame their bounding box). No-op when nothing
    /// matches, so a mistyped query leaves the current view untouched.
    private func focusOnFiltered() {
        let list = filtered
        guard !list.isEmpty else { return }
        let lats = list.map(\.latitude), lons = list.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return }
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLon + maxLon) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.6, 3),
                                    longitudeDelta: max((maxLon - minLon) * 1.6, 3))
        withAnimation(.easeInOut(duration: 0.6)) {
            cameraPosition = .region(MKCoordinateRegion(center: center, span: span))
        }
    }
}
