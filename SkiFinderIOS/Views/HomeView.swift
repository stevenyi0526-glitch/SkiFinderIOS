import SwiftUI

struct HomeView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resorts: ResortStore
    @EnvironmentObject var favorites: FavoriteStore
    @EnvironmentObject var tabRouter: TabRouter
    @EnvironmentObject var nav: NavRouter

    var featured: [Resort] { Array(resorts.resorts.prefix(6)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HeroSection()

                // 3D Globe showcase — our iconic feature; jumps to the 3D Globe tab.
                Button {
                    tabRouter.open(.explore3d)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "globe.americas.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(language.t("home.globe.badge"))
                                .font(.caption2.bold())
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(.white.opacity(0.22), in: Capsule())
                                .foregroundStyle(.white)
                            Text(language.t("home.globe.title"))
                                .font(.headline).foregroundStyle(.white)
                            Text(language.t("home.globe.subtitle"))
                                .font(.caption).foregroundStyle(.white.opacity(0.9))
                                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.headline).foregroundStyle(.white.opacity(0.9))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(colors: [Color.blue, Color.indigo],
                                       startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 20)
                    )
                }
                .buttonStyle(.plain)

                // Feature grid
                let features: [(String, String, String, Color)] = [
                    ("mountain.2.fill", language.t("home.features.resortsTitle"), language.t("home.features.resortsDesc"), .cyan),
                    ("sparkles", language.t("home.features.aiTitle"), language.t("home.features.aiDesc"), .purple),
                    ("rosette", language.t("home.features.reviewsTitle"), language.t("home.features.reviewsDesc"), .orange),
                    ("person.3.fill", language.t("home.features.communityTitle"), language.t("home.features.communityDesc"), .green),
                ]
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(features, id: \.1) { f in
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: f.0)
                                .font(.title2)
                                .foregroundStyle(f.3)
                                .frame(width: 40, height: 40)
                                .background(f.3.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                            Text(f.1).font(.subheadline.bold())
                                .lineLimit(2, reservesSpace: true)
                                .minimumScaleFactor(0.85)
                            Text(f.2).font(.caption).foregroundStyle(.secondary)
                                .lineLimit(3, reservesSpace: true)
                                .minimumScaleFactor(0.85)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(14)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    }
                }

                // Featured resorts
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(language.t("home.featuredTitle")).font(.title3.bold())
                            Text(language.t("home.featuredSubtitle")).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        // Open the Explore tab AT ITS ROOT (all resorts). A plain
                        // selection change resumes whatever screen was left pushed
                        // on that tab — e.g. a previously viewed resort detail —
                        // which read as "View All navigated to Zermatt".
                        Button {
                            tabRouter.open(.explore)
                        } label: {
                            Label(language.t("home.viewAll"), systemImage: "arrow.right")
                                .font(.caption.bold())
                        }
                    }
                    if resorts.isLoading && resorts.resorts.isEmpty {
                        ForEach(0..<3, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemBackground))
                                .frame(height: 280)
                        }
                    } else {
                        ForEach(featured) { resort in
                            ResortCard(resort: resort, onTap: { nav.push(.resortDetail(id: resort.id)) })
                        }
                    }
                }

                // CTA cards
                VStack(spacing: 14) {
                    ctaCard(icon: "calendar", title: language.t("home.ctaPlanTitle"),
                            desc: language.t("home.ctaPlanDesc"),
                            btn: language.t("home.ctaPlanBtn"),
                            colors: [.green, .teal],
                            route: .itinerary)
                    ctaCard(icon: "sparkles", title: language.t("home.ctaAiTitle"),
                            desc: language.t("home.ctaAiDesc"),
                            btn: language.t("home.ctaAiBtn"),
                            colors: [.blue, .indigo],
                            route: .aiPicks)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
        }
        .scrollIndicators(.hidden)
        .navigationTitle("Ski Finder")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        .refreshable {
            await resorts.loadAll()
            await favorites.refresh()
        }
    }

    private func ctaCard(icon: String, title: String, desc: String, btn: String, colors: [Color], route: AppRoute) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon).font(.title)
                .padding(10).background(.white.opacity(0.2), in: Circle())
            Text(title).font(.title3.bold())
            Text(desc).font(.subheadline).opacity(0.9)
            NavigationLink(value: route) {
                Text(btn).font(.subheadline.bold())
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.white, in: Capsule())
                    .foregroundStyle(.black)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 20))
    }
}
