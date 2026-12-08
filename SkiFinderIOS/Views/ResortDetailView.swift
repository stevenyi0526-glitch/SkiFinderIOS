import SwiftUI
import MapKit

struct ResortDetailView: View {
    let resortId: String
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore
    @EnvironmentObject var favorites: FavoriteStore
    @EnvironmentObject var nav: NavRouter

    @State private var resort: Resort?
    @State private var subResorts: [SubResort] = []
    @State private var related: [Resort] = []
    @State private var loading = true

    var body: some View {
        ScrollView {
            if let r = resort {
                content(r)
            } else if loading {
                ProgressView().padding(40)
            } else {
                VStack(spacing: 12) {
                    Text(language.t("detail.notFound")).font(.headline)
                    NavigationLink(value: AppRoute.explore) {
                        Text(language.t("detail.back"))
                    }
                }.padding(40)
            }
        }
        .navigationTitle(resort?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        .task { await load() }
    }

    @ViewBuilder
    private func content(_ r: Resort) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            // Hero
            ZStack(alignment: .bottomLeading) {
                AsyncRemoteImage(url: r.image_url).frame(height: 280).clipped()
                LinearGradient(colors: [.black.opacity(0.7), .clear], startPoint: .bottom, endPoint: .top)
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "mappin.circle.fill").foregroundStyle(.white.opacity(0.85))
                        Text("\(r.location), \(r.country)").foregroundStyle(.white.opacity(0.85)).font(.caption)
                    }
                    Text(r.name).font(.title.bold()).foregroundStyle(.white)
                }
                .padding(16)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .topTrailing) {
                HStack {
                    FavoriteHeartButton(resortId: r.id, padding: 10)
                    if !r.website.isEmpty, let u = URL(string: r.website) {
                        Link(destination: u) {
                            Image(systemName: "safari").padding(10).background(.ultraThinMaterial, in: Circle())
                                .foregroundStyle(.white)
                        }
                    }
                    if !r.booking_url.isEmpty, let u = URL(string: r.booking_url) {
                        Link(destination: u) {
                            Text(language.t("detail.book")).font(.caption.bold())
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(.blue, in: Capsule())
                                .foregroundStyle(.white)
                        }
                    }
                    AireaseButton(resort: r)
                }
                .padding(12)
            }
            // Quick bar
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 18) {
                    StarRating(rating: r.rating, size: 18)
                    if !r.price_range.isEmpty { PriceBadge(priceRange: r.price_range) }
                    if !r.airport_code.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "airplane").foregroundStyle(.blue)
                            Text(r.airport_code).font(.caption.bold())
                        }
                    }
                }
                if !r.bestForList.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack { ForEach(r.bestForList, id: \.self) { Tag(text: language.term($0)) } }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

            // Stats
            ResortStatsView(resort: r)

            // Weather
            WeatherCard(resortId: r.id)

            // Included resorts — each row jumps to AirEase flights for that
            // sub-area (mirrors the web's per-sub "Book Flight" affordance). The
            // whole row is tappable, including the text/stats below the image.
            if !subResorts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text(language.t("related.included")).font(.headline)
                    ForEach(subResorts) { sr in
                        includedRow(sr, airport: r.airport_code)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Description
            VStack(alignment: .leading, spacing: 10) {
                Text(language.t("detail.about")).font(.headline)
                Text(r.localizedDescription(language.current)).font(.subheadline).foregroundStyle(.primary.opacity(0.85))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))

            // Trails
            TrailMap(resort: r)

            // Amenities
            if !r.amenitiesList.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(language.t("detail.amenities")).font(.headline)
                    LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 8) {
                        ForEach(r.amenitiesList, id: \.self) { item in
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                Text(language.term(item)).font(.caption)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
            }

            // 3D globe view (replaces the web's CesiumGlobe)
            ResortGlobeCard(resort: r)

            // Flights via AirEase (mirrors web's FlightOptions)
            FlightOptions(resort: r)

            // Hotels + restaurants on a map (matches web's NearbyPlaces)
            NearbyPlaces(resort: r)

            // Related
            if !related.isEmpty {
                let others = related.filter { $0.id != r.id }
                VStack(alignment: .leading, spacing: 10) {
                    Text(language.t("related.related")).font(.headline)
                    if others.isEmpty {
                        // "Related" often contains only this resort itself —
                        // say so instead of a header over blank space.
                        Text(language.t("related.none"))
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(others) { other in
                            ResortCard(resort: other, onTap: { nav.push(.resortDetail(id: other.id)) })
                        }
                    }
                }
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private func includedRow(_ sr: SubResort, airport: String) -> some View {
        let row = HStack(spacing: 12) {
            AsyncRemoteImage(url: sr.image_url)
                .frame(width: 70, height: 70).clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(sr.name).font(.subheadline.bold())
                Text(sr.description).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                HStack(spacing: 6) {
                    Tag(text: "\(sr.elevation_peak)m \(language.t("map.peak"))", color: .indigo)
                    Tag(text: "\(sr.total_runs) \(language.t("trail.runsSuffix"))", color: .teal)
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "airplane").font(.caption).foregroundStyle(.blue)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))

        if let url = aireaseSubURL(subName: sr.name, airport: airport) {
            Link(destination: url) { row }.buttonStyle(.plain)
        } else {
            row
        }
    }

    /// AirEase deep link for an included sub-area — mirrors the web's
    /// `airease.ai/external/ski?resort=<sub>&arrival=<parent airport>`.
    private func aireaseSubURL(subName: String, airport: String) -> URL? {
        var comps = URLComponents(string: "https://airease.ai/external/ski")
        var items = [URLQueryItem(name: "resort", value: subName)]
        if !airport.isEmpty { items.append(URLQueryItem(name: "arrival", value: airport)) }
        comps?.queryItems = items
        return comps?.url
    }

    private func load() async {
        // `.task` re-fires when this view reappears after a pushed child (e.g. a
        // related resort) is popped. If we already have the resort, don't reload:
        // reflowing the content would lose the user's scroll position. Skipping
        // lets NavigationStack restore the previous offset. (A failed first load
        // leaves `resort == nil`, so it can still retry on the next appearance.)
        guard resort == nil else { return }
        loading = true
        defer { loading = false }
        do {
            let r = try await API.Resorts.get(resortId)
            self.resort = r
            async let subs = (try? await API.Resorts.subResorts(parent: resortId)) ?? []
            async let rel: [Resort] = (try? await API.Resorts.list(location: r.location)) ?? []
            self.subResorts = await subs
            self.related = await rel
        } catch {
            print("detail load: \(error)")
            self.resort = resortStore.resort(id: resortId)
        }
    }
}

struct MapKitView: UIViewRepresentable {
    let latitude: Double
    let longitude: Double
    let label: String

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let region = MKCoordinateRegion(center: coord, span: MKCoordinateSpan(latitudeDelta: 0.4, longitudeDelta: 0.4))
        map.setRegion(region, animated: false)
        let pin = MKPointAnnotation()
        pin.coordinate = coord
        pin.title = label
        map.addAnnotation(pin)
        return map
    }
    func updateUIView(_ uiView: MKMapView, context: Context) {}
}
