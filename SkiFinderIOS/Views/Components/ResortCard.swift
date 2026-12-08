import SwiftUI

struct ResortCard: View {
    let resort: Resort
    /// Tap action — callers push via the tab's `NavRouter`
    /// (`nav.push(.resortDetail(id:))`). The card is deliberately a plain
    /// Button, never a NavigationLink: a `NavigationLink` inside a `ScrollView`
    /// acts as the container's default action and steals stray taps from
    /// sibling controls (tapping Explore's search field used to navigate).
    let onTap: () -> Void

    @EnvironmentObject var language: LanguageManager

    var body: some View {
        Button(action: onTap) { cardContent }
            .buttonStyle(.plain)
            .overlay(alignment: .topTrailing) {
                FavoriteHeartButton(resortId: resort.id)
                    .padding(10)
            }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                AsyncRemoteImage(url: resort.image_url)
                    .frame(height: 200)
                    .clipped()
                if !resort.price_range.isEmpty {
                    PriceBadge(priceRange: resort.price_range)
                        .padding(10)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(resort.name).font(.headline).lineLimit(1)
                    Spacer()
                    StarRating(rating: resort.rating)
                }
                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Text("\(resort.location), \(resort.country)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !resort.description.isEmpty {
                    Text(resort.localizedDescription(language.current))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .padding(.top, 2)
                }
                HStack(spacing: 14) {
                    Label("\(resort.elevation_peak)m", systemImage: "arrow.up.right")
                        .labelStyle(.titleAndIcon)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Label("\(resort.total_runs) \(language.t("trail.runsSuffix"))", systemImage: "figure.skiing.downhill")
                        .labelStyle(.titleAndIcon)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }
            .padding(12)
        }
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(.separator).opacity(0.5), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.05), radius: 6, x: 0, y: 2)
        // Confine the tap target to exactly the rounded card so the enclosing
        // Button/NavigationLink can never catch taps outside the visible card
        // (e.g. on controls above/beside it in the same scroll column).
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// Heart toggle with a login gate. Favorites require a signed-in (non-guest)
/// account: a guest tap shows a prompt whose "Log In" button opens the login
/// screen. Used by the resort cards and the detail hero so the behavior is
/// identical everywhere (previously the detail page let guests favorite while
/// the cards blocked it — an inconsistency QA flagged).
struct FavoriteHeartButton: View {
    let resortId: String
    var padding: CGFloat = 8

    @ObservedObject private var auth = AuthManager.shared
    @EnvironmentObject private var favorites: FavoriteStore
    @EnvironmentObject private var language: LanguageManager
    @State private var showLoginAlert = false
    @State private var showLogin = false
    @State private var showError = false

    private var isFavorite: Bool { favorites.contains(resortId) }

    var body: some View {
        Button {
            if auth.user == nil || auth.user?.isGuest == true {
                showLoginAlert = true
            } else {
                Task { await toggle() }
            }
        } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .foregroundStyle(isFavorite ? .pink : .white)
                .padding(padding)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .alert(language.t("favorites.loginRequired"), isPresented: $showLoginAlert) {
            Button(language.t("auth.login")) { showLogin = true }
            Button(language.t("common.cancel"), role: .cancel) { }
        }
        .alert(language.t("common.networkError"), isPresented: $showError) {
            Button(language.t("common.ok"), role: .cancel) { }
        }
        .sheet(isPresented: $showLogin) {
            NavigationStack { LoginView() }
                .environmentObject(AuthManager.shared)
                .environmentObject(LanguageManager.shared)
        }
        // Close the login sheet once sign-in succeeds (covers the case where the
        // user navigated Login → Register inside the sheet before signing in).
        .onChange(of: auth.authEpoch) { _, _ in showLogin = false }
    }

    private func toggle() async {
        // Surface failures (e.g. offline) instead of the tap doing nothing.
        do { try await favorites.toggleThrowing(resortId) }
        catch { showError = true }
    }
}
