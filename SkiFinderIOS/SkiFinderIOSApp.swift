import SwiftUI

@main
struct SkiFinderIOSApp: App {
    @StateObject private var auth = AuthManager.shared
    @StateObject private var language = LanguageManager.shared
    @StateObject private var favorites = FavoriteStore()
    @StateObject private var resorts = ResortStore()
    @StateObject private var itineraries = ItineraryStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(auth)
                .environmentObject(language)
                .environmentObject(favorites)
                .environmentObject(resorts)
                .environmentObject(itineraries)
                // Pin the whole app to the default text size so the layout stays
                // stable regardless of the user's system Dynamic Type / larger-text
                // accessibility setting. This propagates through the environment to
                // all descendants — text, buttons, Pickers/Menus, DatePickers,
                // TextFields, Forms, alerts, and pushed/presented screens.
                .dynamicTypeSize(.large)
                // Pin the locale to the in-app language so date pickers and other
                // locale-aware formatting render months/labels in the chosen
                // language (e.g. "6月" in Chinese instead of "Jun").
                .environment(\.locale, Locale(identifier: language.current == .zhTW ? "zh_Hant_TW" : "en_US"))
                .task {
                    await auth.bootstrap()
                    await resorts.loadAll()
                    await favorites.refresh()
                }
        }
    }
}
