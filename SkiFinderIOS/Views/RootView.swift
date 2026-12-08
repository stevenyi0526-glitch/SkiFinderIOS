import SwiftUI

enum AppTab: Hashable {
    case home, explore, explore3d, favorites, more
}

/// Lets non-tab views (e.g. the Home page's 3D-globe banner) switch the active tab.
final class TabRouter: ObservableObject {
    @Published var selection: AppTab = .home
    /// Bumped by `open(_:)`; the target tab's NavStack observes it and pops to
    /// root. Tabs normally resume their old stack when reselected — but an
    /// explicit jump like Home's "View All" means "show that tab's home", not
    /// "resume whatever detail was left open there" (which read as a bug:
    /// View All appearing to navigate to Zermatt).
    @Published private(set) var resetEpoch = 0
    private(set) var resetTarget: AppTab?

    /// Switch to `tab` AND pop its navigation stack to the root.
    func open(_ tab: AppTab) {
        resetTarget = tab
        selection = tab
        resetEpoch += 1
    }
}

struct RootView: View {
    @StateObject private var tabRouter = TabRouter()
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var auth: AuthManager
    @EnvironmentObject var favorites: FavoriteStore
    @EnvironmentObject var resorts: ResortStore
    @EnvironmentObject var itineraries: ItineraryStore

    var body: some View {
        TabView(selection: $tabRouter.selection) {
            NavStack(tab: .home, root: HomeView()).tabItem {
                Label(language.t("nav.home"), systemImage: "house.fill")
            }.tag(AppTab.home)

            NavStack(tab: .explore, root: ExploreView()).tabItem {
                Label(language.t("nav.explore"), systemImage: "magnifyingglass")
            }.tag(AppTab.explore)

            NavStack(tab: .explore3d, root: Explore3DView()).tabItem {
                Label(language.t("nav.explore3d"), systemImage: "globe")
            }.tag(AppTab.explore3d)

            NavStack(tab: .favorites, root: FavoritesView()).tabItem {
                Label(language.t("nav.favorites"), systemImage: "heart.fill")
            }.tag(AppTab.favorites)

            NavStack(tab: .more, root: MoreView()).tabItem {
                Label(language.t("nav.more"), systemImage: "square.grid.2x2.fill")
            }.tag(AppTab.more)
        }
        .environmentObject(tabRouter)
        // When the signed-in account changes (login / logout / anonymous
        // bootstrap), the user-scoped stores must follow it. Clear the previous
        // account's data right away so it never lingers (e.g. after logout),
        // reload the resort catalog if it failed to load earlier (offline cold
        // start), then refetch favorites/itineraries for the new account.
        .onChange(of: auth.user?.id) { _, _ in
            favorites.clear()
            itineraries.clear()
            Task {
                if resorts.resorts.isEmpty { await resorts.loadAll() }
                await favorites.refresh()
                await itineraries.refresh()
            }
        }
    }
}

/// Per-tab navigation path owner. ALL programmatic pushes must go through this
/// (`nav.push(route)`) so the path binding stays the single source of truth.
/// Never mix in `.navigationDestination(item:)` / `isPresented:` pushes: they
/// are not represented in a bound path, and SwiftUI stacks them ON TOP of any
/// later path-driven push — producing ghost screens (e.g. Zermatt → Verbier →
/// Zermatt from just two taps).
final class NavRouter: ObservableObject {
    @Published var path = NavigationPath()
    func push(_ route: AppRoute) { path.append(route) }
}

/// Wraps each tab's root view in a NavigationStack with a shared route handler.
struct NavStack<Root: View>: View {
    let tab: AppTab
    let root: Root
    @StateObject private var router = NavRouter()
    @ObservedObject private var auth = AuthManager.shared
    @EnvironmentObject private var tabRouter: TabRouter
    var body: some View {
        NavigationStack(path: $router.path) {
            root
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .home: HomeView()
                    case .explore: ExploreView()
                    case .explore3d: Explore3DView()
                    case .resortDetail(let id): ResortDetailView(resortId: id)
                    case .favorites: FavoritesView()
                    case .compare: CompareResortsView()
                    case .itinerary: ItineraryView()
                    case .itineraryAi: ItinerarySuggestionsView()
                    case .aiPicks: AiRecommendationsView()
                    case .feedback: FeedbackView()
                    case .login: LoginView()
                    case .register: RegisterView()
                    case .deleteAccount: DeleteAccountView()
                    }
                }
        }
        .environmentObject(router)
        // Successful sign-in/registration pops this tab's stack to its root, so
        // the user lands on the tab home rather than on a stale auth screen that
        // was still sitting beneath (e.g. Login → Register → Login chains).
        .onChange(of: auth.authEpoch) { _, _ in
            router.path = NavigationPath()
        }
        // Explicit cross-tab jumps (TabRouter.open) land on this tab's ROOT —
        // otherwise the tab resumes whatever screen was left pushed on it.
        .onChange(of: tabRouter.resetEpoch) { _, _ in
            if tabRouter.resetTarget == tab {
                router.path = NavigationPath()
            }
        }
    }
}
