import SwiftUI

struct FavoritesView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resorts: ResortStore
    @EnvironmentObject var favorites: FavoriteStore
    @EnvironmentObject var nav: NavRouter

    var savedResorts: [Resort] {
        let ids = Set(favorites.favorites.map { $0.resort_id })
        return resorts.resorts.filter { ids.contains($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.t("favorites.title")).font(.title2.bold())
                    Text(language.t("favorites.subtitle")).font(.subheadline).foregroundStyle(.secondary)
                }
                if savedResorts.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "heart").font(.system(size: 40)).foregroundStyle(.secondary)
                        Text(language.t("favorites.empty")).font(.headline)
                        Text(language.t("favorites.emptyDesc")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        NavigationLink(value: AppRoute.explore) {
                            Label(language.t("favorites.exploreBtn"), systemImage: "mountain.2.fill")
                                .padding(.horizontal, 16).padding(.vertical, 10)
                                .background(Color.accentColor, in: Capsule()).foregroundStyle(.white)
                        }
                    }
                    .frame(maxWidth: .infinity).padding(.top, 40)
                } else {
                    ForEach(savedResorts) { resort in
                        ResortCard(resort: resort, onTap: { nav.push(.resortDetail(id: resort.id)) })
                    }
                }
            }
            .padding(16)
        }
        .navigationTitle(language.t("nav.favorites"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        // `savedResorts` needs the resort catalog to resolve favorite ids into
        // cards. If the catalog is empty (e.g. it failed to load during an
        // offline cold start), load it now so favorites render without an app
        // restart, then sync the favorites for the current account.
        .task {
            if resorts.resorts.isEmpty { await resorts.loadAll() }
            await favorites.refresh()
        }
        .refreshable {
            if resorts.resorts.isEmpty { await resorts.loadAll() }
            await favorites.refresh()
        }
    }
}
