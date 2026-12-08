import SwiftUI

struct MoreView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var auth: AuthManager

    var body: some View {
        List {
            Section {
                NavigationLink(value: AppRoute.compare) {
                    Label(language.t("nav.compare"), systemImage: "rectangle.on.rectangle.angled")
                }
                NavigationLink(value: AppRoute.itinerary) {
                    Label(language.t("nav.itineraries"), systemImage: "calendar")
                }
                NavigationLink(value: AppRoute.itineraryAi) {
                    Label(language.t("nav.planTrip"), systemImage: "wand.and.stars")
                }
                NavigationLink(value: AppRoute.aiPicks) {
                    Label(language.t("nav.aiPicks"), systemImage: "sparkles")
                }
                NavigationLink(value: AppRoute.feedback) {
                    Label(language.t("nav.feedback"), systemImage: "envelope")
                }
            }
            Section(language.t("more.account")) {
                if let user = auth.user, !user.isGuest {
                    Label(user.name.isEmpty ? user.email : user.name, systemImage: "person.crop.circle")
                    Button(role: .destructive, action: { auth.logout() }) {
                        Label(language.t("auth.logout"), systemImage: "rectangle.portrait.and.arrow.right")
                    }
                    NavigationLink(value: AppRoute.deleteAccount) {
                        Label(language.t("account.deleteTitle"), systemImage: "trash")
                    }
                    .foregroundStyle(.red)
                } else {
                    NavigationLink(value: AppRoute.login) {
                        Label(language.t("auth.login"), systemImage: "person.crop.circle.badge.plus")
                    }
                    NavigationLink(value: AppRoute.register) {
                        Label(language.t("auth.register"), systemImage: "person.badge.plus")
                    }
                }
            }
            Section(language.t("more.language")) {
                ForEach(Language.allCases) { lang in
                    Button(action: { language.current = lang }) {
                        HStack {
                            Text(lang.displayName)
                            Spacer()
                            if lang == language.current { Image(systemName: "checkmark").foregroundStyle(.accent) }
                        }
                    }
                    .foregroundStyle(.primary)
                }
                ForEach(Language.upcoming, id: \.self) { name in
                    HStack {
                        Text(name).foregroundStyle(.secondary)
                        Spacer()
                        Text("COMING SOON")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .overlay(Capsule().stroke(Color.secondary.opacity(0.35)))
                    }
                }
            }
        }
        .navigationTitle(language.t("nav.more"))
    }
}
