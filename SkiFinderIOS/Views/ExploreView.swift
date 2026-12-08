import SwiftUI

struct ExploreView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore
    @EnvironmentObject var favorites: FavoriteStore

    @State private var searchQuery = ""
    @State private var region = "all"
    @State private var priceRange = "all"
    @State private var difficulty = "all"
    @State private var japow = "all"
    @State private var sortBy = "none"
    @EnvironmentObject var nav: NavRouter

    private static let japowResorts: Set<String> = [
        "Niseko United", "Rusutsu", "Nozawa Onsen Snow Resort", "Furano", "Hakuba Valley"
    ]

    private static let continentMap: [String: String] = [
        "Canada": "North America", "USA": "North America", "United States": "North America", "Mexico": "North America",
        "Japan": "Asia", "South Korea": "Asia", "China": "Asia", "India": "Asia", "Indonesia": "Asia",
        "France": "Europe", "Italy": "Europe", "Switzerland": "Europe", "Austria": "Europe",
        "Germany": "Europe", "Spain": "Europe", "Norway": "Europe", "Sweden": "Europe",
        "Australia": "Oceania", "New Zealand": "Oceania", "Fiji": "Oceania",
        "Chile": "South America", "Argentina": "South America", "Peru": "South America",
        "Colombia": "South America", "Brazil": "South America"
    ]
    private static let continents = ["North America", "Asia", "Europe", "Oceania", "South America"]

    var filtered: [Resort] {
        var list = resortStore.resorts.filter { resort in
            if !searchQuery.isEmpty {
                let q = searchQuery.lowercased()
                if !resort.name.lowercased().contains(q),
                   !resort.location.lowercased().contains(q),
                   !resort.country.lowercased().contains(q) {
                    return false
                }
            }
            let continent = Self.continentMap[resort.country] ?? "Other"
            if region != "all", continent != region { return false }
            if priceRange != "all", resort.price_range != priceRange { return false }
            if japow != "all", !Self.japowResorts.contains(resort.name) { return false }
            if difficulty != "all" {
                let total = resort.beginner_runs + resort.intermediate_runs + resort.advanced_runs
                var level = "intermediate"
                if total > 0 {
                    let bP = Double(resort.beginner_runs) / Double(total)
                    let aP = Double(resort.advanced_runs) / Double(total)
                    if bP > 0.4 { level = "beginner" }
                    else if aP > 0.4 { level = "expert" }
                    else if aP > 0.3 { level = "advanced" }
                }
                if level != difficulty { return false }
            }
            return true
        }
        switch sortBy {
        case "rating_desc": list.sort { $0.rating > $1.rating }
        case "rating_asc": list.sort { $0.rating < $1.rating }
        default: break
        }
        return list
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Fixed header — kept OUT of the ScrollView (one layer above the
            // list) so the search field / filters are never siblings of the
            // resort cards. Together with the cards being Buttons (not
            // NavigationLinks), a tap on search/filters can't trigger a push.
            VStack(alignment: .leading, spacing: 12) {
                Text(language.t("explore.title")).font(.title2.bold())
                SearchFiltersBar(searchQuery: $searchQuery, region: $region, priceRange: $priceRange,
                                  difficulty: $difficulty, japow: $japow, sortBy: $sortBy,
                                  regions: Self.continents)
                Text("\(language.t("explore.showing")) \(filtered.count) \(language.t("explore.resorts"))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView {
                LazyVStack(spacing: 14) {
                    if filtered.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "face.dashed").font(.largeTitle).foregroundStyle(.secondary)
                            Text(language.t("explore.noResults")).font(.headline)
                            Text(language.t("explore.noResultsDesc")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 40)
                    } else {
                        ForEach(filtered) { resort in
                            ResortCard(resort: resort, onTap: { nav.push(.resortDetail(id: resort.id)) })
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .refreshable { await resortStore.loadAll(); await favorites.refresh() }
        }
        .navigationTitle(language.t("nav.explore"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
    }
}
