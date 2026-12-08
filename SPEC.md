# SkiFinder iOS — System Spec

Scope: the native iOS client in this directory. Backend internals are documented in `../skifinder/backend/SPEC.md`; the web client lives in `../skifinder` (Vite/React).
Everything below was derived from the source in `SkiFinderIOS/` plus the QA docs in this folder. File references are relative to `SkiFinderIOS/SkiFinderIOS/` unless stated. "Verified" = read in code; "suspected" = inferred, not runtime-tested. Nothing here was verified by building or running.

---

## 1. Overview

| Item | Value | Source |
|---|---|---|
| App | SwiftUI iPhone app, native counterpart of skifinder.ai | — |
| Display / product name | `SkiFinderAI` | `project.pbxproj` `INFOPLIST_KEY_CFBundleDisplayName`, `PRODUCT_NAME` |
| Target name | `SkiFinderAI` (project file is `SkiFinderIOS.xcodeproj`, source folder `SkiFinderIOS/`) | pbxproj |
| Bundle id | `ai.skifinder.app` | pbxproj |
| Version / build | `MARKETING_VERSION = 1.05`, `CURRENT_PROJECT_VERSION = 1` | pbxproj (Debug + Release) |
| Minimum iOS | 17.0 | `IPHONEOS_DEPLOYMENT_TARGET` |
| Devices | iPhone only (`TARGETED_DEVICE_FAMILY = 1`); portrait + landscape; "Designed for iPhone" on Mac allowed, no Catalyst | pbxproj |
| Swift | `SWIFT_VERSION = 5.0`, Xcode 16 project format (`objectVersion = 71`, file-system-synchronized group) | pbxproj |
| Signing | Automatic, team `YXV69VB457` | pbxproj |
| Backend | `https://skifinder.ai` (same production FastAPI backend as the web) | `Info.plist` key `SkiFinderAPIBaseURL` |

Architecture in one paragraph: a thin client with no local database and no business logic beyond filtering/sorting. `SkiFinderIOSApp` creates five `ObservableObject`s (`AuthManager`, `LanguageManager`, `ResortStore`, `FavoriteStore`, `ItineraryStore`) and injects them as environment objects. `RootView` is a 5-tab `TabView`; each tab owns a `NavigationStack` driven by an `AppRoute` enum. All HTTP goes through `actor APIClient` (JSON over `URLSession`, Bearer JWT), wrapped by typed functions in `enum API`. Auth mirrors the web: every install silently registers an anonymous guest account, and real accounts replace it on login/registration. Maps are MapKit. LLM features post a prompt to the backend, which calls Gemini.

```
+---------------------------- iPhone ----------------------------+
| Views (SwiftUI)  -> Stores / AuthManager -> API.* -> APIClient |
|                     (in-memory only)        (URLSession, JWT)  |
| AsyncRemoteImage -> ImageLoader (own URLSession + NSCache)     |
+------------------------------|---------------------------------+
                               | HTTPS
                               v
        https://skifinder.ai/api/*      (FastAPI; see backend SPEC)
        https://skifinder.ai/resorts/*.jpg, /homebackground.jpg,
        /api/hotels/img/*.jpg           (images)
                               |
          backend -> Postgres, Open-Meteo, Gemini, AirEase
Outbound links opened in Safari/other apps: airease.ai, maps.google.com,
resort website / booking_url, mailto:
```

## 2. Tech stack

- **UI**: SwiftUI only (`NavigationStack`, `TabView`, `Form`, `Map`). Two `UIViewRepresentable` wrappers around `MKMapView` (`ResortGlobe`, and an unused `MapKitView`).
- **Concurrency**: async/await throughout; `APIClient` and `ImageLoader` are `actor`s; `AuthManager`, `LanguageManager`, and all stores are `@MainActor`. No Combine pipelines are written by hand (only `@Published`/`ObservableObject`).
- **Maps / "globe"**: MapKit only. `Explore3DView` uses the iOS 17 SwiftUI `Map(position:selection:)` with `.hybrid(elevation: .realistic)`; the resort-detail map uses `MKMapView` with `MKHybridMapConfiguration(elevationStyle: .realistic)` and a pitched `MKMapCamera`. No SceneKit, no WebKit, no CesiumJS (the web uses Cesium + Google 3D tiles).
- **Third-party packages**: none. No Swift packages (`packageReferences` absent from pbxproj, no `Package.resolved`), no CocoaPods, no frameworks in the Frameworks phase.
- **Persistence**: `UserDefaults` only (token, credentials, language). No Keychain, Core Data, SwiftData or files. Image bytes are cached by `URLCache`.
- **Capabilities / entitlements**: none (no `.entitlements` file). No push, no location, no camera. `ITSAppUsesNonExemptEncryption = NO`.
- **Tests**: no test targets.

## 3. Build / run / release

- Open `SkiFinderIOS.xcodeproj` in Xcode 16+. There is no checked-in shared scheme; Xcode auto-generates one named after the target, **`SkiFinderAI`** (the QA docs build with `xcodebuild -scheme SkiFinderAI`). `README.md` says scheme `SkiFinderIOS` and default backend `localhost:3333` — both are stale.
- New Swift files dropped into `SkiFinderIOS/` are compiled automatically (synchronized folder); the pbxproj does not list files. `Info.plist` is the only membership exception.
- **API base URL**: `APIConfig.baseURL` (`Networking/APIClient.swift:5-12`) reads `Info.plist` key `SkiFinderAPIBaseURL` (currently `https://skifinder.ai`); if the key is missing/empty it falls back to `http://localhost:3333`. It is a `static var`, so it can also be assigned at runtime before the first request.
- **Local backend**: set `SkiFinderAPIBaseURL` to `http://localhost:3333` (simulator) or the Mac's LAN IP (device). Plain HTTP works because `NSAllowsArbitraryLoads` is `true` (set in both `Info.plist` and build settings). Caution from `../skifinder/docs/ops/DEBUG_LOG.md`: the backend's local `.env` points at the production RDS database, so a "local" backend still writes production data.
- **Info.plist** is merged: `GENERATE_INFOPLIST_FILE = YES` plus `SkiFinderIOS/Info.plist` (ATS + base URL only).
- **Release / App Store notes found in the docs**
  - Account deletion is an App Review requirement; implemented in-app (`DeleteAccountView`, More > Account > Delete Account) against `DELETE /api/account`. The web support page (`../skifinder/public/support/index.html`) points users to the in-app flow.
  - Privacy policy: `../skifinder/docs/ops/PRIVACY_POLICY.md` (operator C&K Capital Limited, effective 2026-06-16), published at `../skifinder/public/privacy/`. It states the app does not request device location — true in code (no `CLLocationManager`, no usage-description keys).
  - Support / password reset contact: `steven.yi@airease.ai` (hardcoded in `Views/AuthViews.swift:63` and in strings).
  - `DEBUG.md` records archives v1.01 (build 1), v1.01 (2) / v1.02, v1.03; the project is now at 1.05. QA must test the latest archive; several "retest failed" reports were stale builds.
  - Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in the target build settings (both configurations).
  - App icon: single 1024 px asset `Assets.xcassets/AppIcon.appiconset/icon-1024.png`. Accent color `#0A82F2`-ish blue in `AccentColor.colorset`.

## 4. Directory map

```
SkiFinderIOS/                      project root
  SkiFinderIOS.xcodeproj/          Xcode project (one target: SkiFinderAI)
  README.md                        original overview (partly stale, see section 3)
  DEBUG.md, QA_BUGFIX*.md          QA batches 1-12 with root causes
  build/                           build output (ignore)
  SkiFinderIOS/                    all sources (auto-synced into the target)
    SkiFinderIOSApp.swift          @main; creates stores, env injection, pins Dynamic Type + locale, startup task
    Info.plist                     ATS exception + SkiFinderAPIBaseURL
    Assets.xcassets/               AppIcon, AccentColor
    Networking/
      APIClient.swift              APIConfig.baseURL, APIError, actor APIClient (request/retry/errors)
      AuthManager.swift            anonymous bootstrap, login/register/logout/delete, token + credential storage
      Endpoints.swift              enum API: typed wrappers per backend resource
    Models/
      Resort.swift                 Resort, SubResort
      Entities.swift               Favorite, Itinerary(+Write), Feedback, Weather, UserAccount, token responses
      Hotel.swift                  Hotel (lenient decoder; also used for restaurants), HotelsResponse, PlacesResponse, PlacesMoreResponse
      AireaseFlight.swift          AireaseFlight / Entry / SearchResponse (lenient)
      JSONValue.swift              untyped JSON enum for free-form arrays and LLM output
    State/
      Stores.swift                 ResortStore, FavoriteStore, ItineraryStore
      LanguageManager.swift        Language enum, LanguageManager, AppleLanguages override
      AppRoute.swift               navigation route enum
    Localization/Strings.swift     en + zh-TW string tables (307 keys each) and zhTerms vocabulary map
    UI/EarthTones.swift            Color.terracotta, Color.terracottaLight
    Views/
      RootView.swift               TabView, TabRouter, NavRouter, NavStack (route -> view switch)
      HomeView.swift               hero, globe banner, feature grid, 6 featured resorts, CTA cards
      ExploreView.swift            search + filters + resort list
      Explore3DView.swift          world map of all resorts ("3D Globe" tab)
      ResortDetailView.swift       resort detail page; also holds unused MapKitView
      FavoritesView.swift          saved resorts
      CompareResortsView.swift     side-by-side comparison; also defines FlowLayout
      ItineraryView.swift          itinerary CRUD
      ItinerarySuggestionsView.swift  AI trip suggester
      AiRecommendationsView.swift  AI resort picks
      FeedbackView.swift           feedback form
      AuthViews.swift              isValidEmail(), LoginView, RegisterView
      DeleteAccountView.swift      account deletion flow
      MoreView.swift               "More" tab: feature links, account, language
      Components/
        AsyncRemoteImage.swift     image view + ImageLoader actor
        ResortCard.swift           list card + FavoriteHeartButton (login gate)
        Badges.swift               PriceBadge, StarRating, Tag
        HeroSection.swift          home hero
        SearchFiltersBar.swift     Explore search field + collapsible filters
        ResortStatsView.swift      ResortStatsView (4 stat tiles) + TrailMap (run breakdown bars)
        WeatherCard.swift          current conditions
        ResortGlobe.swift          ResortGlobe (MKMapView) + ResortGlobeCard (2D/3D toggle)
        FlightOptions.swift        AirEase flight search + Airport/AirportCatalog (departure autocomplete)
        NearbyPlaces.swift         hotels + restaurants map: ranked pins, contact card, load more, sort
        AireaseButton.swift        "Book Flight" deep link
        LanguageMenu.swift         toolbar globe menu
```

## 5. App structure & navigation

- **Entry** (`SkiFinderIOSApp.swift`): `RootView()` with env objects; `.dynamicTypeSize(.large)` pins text size app-wide (system Dynamic Type is ignored by design); `.environment(\.locale, zh_Hant_TW | en_US)` follows the in-app language. Startup `.task`: `auth.bootstrap()` -> `resorts.loadAll()` -> `favorites.refresh()`, sequentially.
- **Tabs** (`RootView.swift`, `AppTab`): Home, Explore, 3D Globe (`explore3d`), Favorites, More. Each is wrapped in `NavStack`, which owns a `NavRouter` (`@Published path: NavigationPath`) and registers one `navigationDestination(for: AppRoute.self)` mapping every route to its view.
- **`AppRoute`** (`State/AppRoute.swift`): `home, explore, explore3d, resortDetail(id:), favorites, compare, itinerary, itineraryAi, aiPicks, feedback, login, register, deleteAccount`.
- **Rule (do not break)**: all pushes go through the bound path — `nav.push(route)` or `NavigationLink(value: AppRoute…)`. Never add `.navigationDestination(item:)` / `isPresented:`; mixing mechanisms caused ghost screens (DEBUG.md batch 11). Resort cards are plain `Button`s calling `nav.push`, never `NavigationLink`s (tap-stealing inside `ScrollView`, batches 1 and 3).
- **Cross-tab jumps**: `TabRouter.open(tab)` switches tab and pops that tab's stack to root (via `resetEpoch`). Used by Home's "View all" (-> Explore) and the globe banner (-> 3D Globe). Plain tab-bar taps resume the old stack.
- **Pop-to-root on sign-in**: `AuthManager.authEpoch` increments on successful login/registration; every `NavStack` resets its path. Not bumped on logout/delete.
- **Pushing tab roots**: `NavigationLink(value: .explore)` (hero button, Favorites empty state, detail "not found") pushes a second `ExploreView` onto the current tab's stack rather than switching tabs. Same for hero "AI Picks" -> `.aiPicks`.
- **Account change sync** (`RootView.swift:62-70`): on `auth.user?.id` change, favorites and itineraries are cleared and refetched; the catalog is reloaded if empty.
- **No deep links / URL schemes / universal links** exist.

## 6. Screens & features

### 6.1 Home — `Views/HomeView.swift`, `Components/HeroSection.swift`
Hero image `/homebackground.jpg` (resolved against the base URL) with title, badge, and two buttons (Explore, AI Picks). Globe banner -> 3D Globe tab. Static 4-tile feature grid. "Featured" = first 6 of `ResortStore.resorts` (server-sorted by `-rating`). Two CTA cards -> Itinerary, AI Picks. Pull-to-refresh reloads catalog + favorites. Skeleton tiles while the catalog is loading and empty; no error UI if the load fails (`ResortStore.error` is never displayed anywhere).

### 6.2 Explore + filters — `Views/ExploreView.swift`, `Components/SearchFiltersBar.swift`
Client-side filtering of the in-memory catalog: text search (name/location/country), region (continent via a hardcoded country->continent map), price range (`budget|moderate|premium|luxury`), difficulty, J-Pow (hardcoded set of 5 resort names), sort by rating asc/desc. Difficulty is computed: beginner share > 0.4 -> beginner; advanced share > 0.4 -> expert; > 0.3 -> advanced; else intermediate. Header is intentionally outside the `ScrollView`. Edge: a country missing from the map becomes "Other" and is hidden whenever a region is selected (today: Portes du Soleil, country `France/Switzerland`).

### 6.3 3D Globe — `Views/Explore3DView.swift`
SwiftUI `Map` with one terracotta `Marker` per filtered resort and, when "Airports" is on, one cyan marker per resort that has airport coordinates (not de-duplicated by airport). Search matches name/location/country/airport code/airport name; country picker built from catalog; changing either flies the camera to the bounding box of matches. 2D/3D switch = `.standard(flat)` vs `.hybrid(realistic)`. Selecting a marker shows a panel (name, location, rating, price, "View Details" -> detail). `.id(language.current)` recreates the map on language change. No crowd level, resort status colours, Street View or fullscreen (web has these).

### 6.4 Resort detail — `Views/ResortDetailView.swift`
Load (`load()`, once per view instance): `GET /resorts/{id}`, then in parallel `GET /resorts/{id}/sub` and `GET /resorts?location=<location>` (related = same `location` string, self filtered out). If the detail request fails, falls back to the cached catalog entry; if that is nil, shows "Resort not found". Guests can open detail pages (the web requires login).
Sections in order: hero image with favorite heart / website link / "Book Tickets" (`booking_url`) / AirEase button; quick bar (rating, price, airport code, best-for tags); stats; weather; included sub-resorts; description (`description_zh` in zh-TW when non-empty); trail breakdown; amenities; map; flights; hotels; related resorts.
- **Stats / trails** (`Components/ResortStatsView.swift`): peak/base elevation shown with `m`, annual snowfall with `in`, skiable terrain with `ac`; units are hardcoded labels, values are shown as stored.
- **Weather** (`Components/WeatherCard.swift`): `GET /weather/{id}`, loaded once, manual refresh button. Shows temperature (C), `conditions` (English string from backend, not localized), `dailySnowfall` (cm), wind (km/h), humidity, UV, raw `lastUpdated`. When the backend returns an all-null payload the card renders dashes and "Unknown".
- **Crowd**: not implemented on iOS.
- **Included resorts**: each row links out to `https://airease.ai/external/ski?resort=<sub name>&arrival=<parent airport>`.
- **Map** (`Components/ResortGlobe.swift`): hidden when lat/lon are 0. 3D = pitched camera (9 km altitude, pitch 65), zoom-out capped at 90 km, pitch auto-restored to 55 when it collapses below 12; 2D = flat standard map. Resort pin + airport pin. The `.id("\(is3D)-\(language)")` on `ResortGlobeCard` is required (see section 14).
- **Flights** (`Components/FlightOptions.swift`): hidden when `airport_code` is empty. Form: departure (IATA code or city name with local autocomplete from `AirportCatalog`, default `HKG`), date (today…+331 days, default +30), cabin (`economy|business|first`), adults 1-9, children 0-8. `GET /airease/search`; shows first 5 results and an "Open in AirEase" link (`https://airease.ai/flights?to=&from=&date=&cabin=&adults=&children=&sortBy=score&source=skifinder&resortName=`). Arrival is always the resort's primary airport (web also offers alternates).
- **Hotels and restaurants** (`Components/NearbyPlaces.swift`, replaced `NearbyHotels.swift` on 2026-12-07): a map only, no list. `GET /places/{id}` gives the stored top 5 of each kind; they are custom `Annotation` pins on a SwiftUI `Map` (340 pt): pink bed = hotel, orange fork = restaurant, each with an optional tag, plus a mountain badge for the resort. Controls: an All / Hotels / Restaurants segmented filter (no counts), then one row with **Load 10 more** and a **Show** menu (Nothing, Stars, Reviews, Price). *Load 10 more* calls `GET /places/{id}/more` (10 of the selected kind, or 5 + 5 under All; looked up live by the backend from a wider area each time) and the camera re-fits, i.e. zooms out. *Show* puts that figure in a tag above every pin (`★ 4.7`, `5.1k`, `$139`; no tag when the place lacks it); there is no ranking, direction or distance option. Tapping a pin — the touch equivalent of the web's hover — shows a card under the map with rating, distance, address, official website, phone (`tel:`) and a Google Maps link; tapping the card opens the website, or Google Maps when there is none (`Hotel.primaryURL`); tapping the pin again or the card's × closes it. Pins are `Annotation`s with their own tap gesture rather than `Marker`s with `Map(selection:)`, because a `Marker` cannot show both a symbol and a text tag. Do not add `.mapStyle(.standard(pointsOfInterest: .excludingAll))`: on iOS 26 it hid `Marker` balloons.

### 6.5 Compare — `Views/CompareResortsView.swift`
Pick any number of resorts from the catalog (search by name/location, tap toggles); selected resorts render as horizontally scrolling 260 pt cards with rating, price, elevations, terrain, runs, lifts, snowfall, amenities. Selection is in-memory per view instance. No network calls.

### 6.6 Favorites — `Views/FavoritesView.swift`, `FavoriteHeartButton` in `Components/ResortCard.swift`
List = catalog filtered by `FavoriteStore` resort ids (so a favorite whose resort is not in the loaded catalog is invisible). Refreshes on appear and pull. Heart button: guests (or `auth.user == nil`) get a "log in" alert whose button presents `LoginView` in a sheet; signed-in users toggle via `POST /favorites` / `DELETE /favorites/{id}`; failures show a network-error alert.

### 6.7 Itineraries — `Views/ItineraryView.swift`
List + inline create/edit form. Fields: title (max 120, trimmed), description (max 500 client-side), start/end date (today…+10 years, end >= start), resort chips with per-resort day steppers (sum cannot exceed trip length). Writes `ItineraryWrite` with dates as `yyyy-MM-dd` and `resorts` as `[{resort_id, resort_name, days}]`. Client-side duplicate-title check (case-insensitive). Unsaved-changes prompt replaces the back button. Delete has no confirmation. Edge cases: `status` is always sent as `"planned"`, including on update; editing an itinerary whose dates are in the past clamps them to today; guests can create itineraries (stored under the anonymous account and effectively lost on login — the web shows a warning banner, iOS does not).

### 6.8 AI recommendations — `Views/AiRecommendationsView.swift`
Form (skill, budget, group, priority, terrain toggles) -> `POST /llm/invoke` with a prompt embedding the whole catalog (id, name, location, country, rating, price, run counts, snowfall, best_for, amenities) and a JSON schema `{recommendations:[{resort_id, match_score, reason}], summary}`. Results are matched back by `resort_id`; unknown ids are dropped; `match_score <= 1` is treated as a fraction and multiplied by 100. Regenerates automatically when the language changes. See section 14 for the silent-failure bug.

### 6.9 AI itinerary suggestions — `Views/ItinerarySuggestionsView.swift`
Form (dates, skill, budget, party size 1-99, free-text prefs max 500 chars / 10 lines) -> `POST /llm/invoke` with the first 10 catalog resorts (top-rated) and schema `{title, description, resorts:[{name, days, reason}], summary}`. Suggested resorts link to detail when the name matches the catalog case-insensitively. The result cannot be saved as an itinerary. Regenerates on language change. Failures are silent.

### 6.10 Feedback — `Views/FeedbackView.swift`
`POST /feedback` with `feedback_type` in `issue|concern|suggestion|resort_suggestion`, trimmed title/description (both required), optional email validated client-side. Works for guests.

### 6.11 Auth — `Networking/AuthManager.swift`, `Views/AuthViews.swift`
- **Guest bootstrap**: `ensureToken()` returns the stored token if any; otherwise tries a form login with stored credentials, otherwise `POST /auth/register-anonymous` and stores the returned token, email and password. Concurrent callers share one `bootstrapTask`.
- **Login**: client validation (email regex, password >= 6) -> `POST /auth/login` (form). 401 is shown as a localized "incorrect email or password". "Forgot password?" opens a `mailto:` (no reset endpoint).
- **Register**: email regex, no whitespace in password, >= 6 chars -> `POST /auth/register` (JSON). Other errors show the backend `detail` verbatim (English) or `HTTP <status>`.
- After either: token + credentials stored, `GET /auth/me`, `authEpoch += 1`. The previous guest account is abandoned server-side; guest data is not migrated.
- **Logout** (`logout()`): clears token/credentials/user, then immediately bootstraps a new anonymous account.
- `UserAccount.isGuest` = `is_anonymous != 0`. UI treats `user == nil` as guest too.

### 6.12 Account deletion — `Views/DeleteAccountView.swift`
Only reachable for non-guest users. Warning -> type `DELETE` -> confirm alert -> `DELETE /api/account` -> `logout()` (new guest session) -> success screen.

### 6.13 Language switching — `State/LanguageManager.swift`, `Components/LanguageMenu.swift`, `MoreView`
See section 10. Available from the toolbar globe on most screens and from More.

### 6.14 More — `Views/MoreView.swift`
Links to Compare, Itineraries, Plan Trip (AI itinerary), AI Picks, Feedback; account section (name/email + Log out + Delete Account, or Log in + Sign up); language list with greyed "COMING SOON" rows.

## 7. Networking layer

**`APIClient`** (`Networking/APIClient.swift`)
- URL = `APIConfig.baseURL + path`; query items from a `[String: String?]` dictionary (nil values dropped).
- Headers: `Accept: application/json`; `Content-Type` only when a body exists; `Authorization: Bearer <token>` when `authenticated` (default **true**).
- `authenticated: true` first awaits `AuthManager.ensureToken()` (line 70). Consequence: even public endpoints such as `/resorts` and `/weather` cannot be called until a token exists, so the catalog depends on `register-anonymous` succeeding. Only hotels and AirEase calls pass `authenticated: false`.
- Timeouts: 30 s request, 60 s resource. No caching configuration, no offline queue.
- **Retry**: exactly one, only on HTTP 401 for authenticated calls: clear token -> `ensureToken()` (stored-credential login, else new anonymous account) -> replay. No retry on network errors or 5xx.
- **Errors**: non-2xx -> `APIError(status, detail)` where `detail` is the JSON body's `detail` **only if it is a string** (line 102-103). FastAPI 422 responses carry an array, so they surface as `"HTTP 422"`. Transport errors propagate as `URLError`.
- 204 -> empty `Data`; `requestVoid` ignores the body.
- **Decoding**: plain `JSONDecoder()`, no key or date strategy. Model property names equal JSON keys (snake_case for backend models, camelCase for AirEase/weather). All dates are decoded as `String`. Free-form arrays and LLM output use `JSONValue`. A decoding failure in any element fails the whole response.

**`AuthManager`** (`Networking/AuthManager.swift`) builds its own requests with `URLSession.shared` for `/auth/login`, `/auth/register`, `/auth/register-anonymous` (no Bearer header, no retry).
- **Storage: `UserDefaults.standard`, not Keychain** — keys `skifinder_token` (JWT), `skifinder_email`, `skifinder_password` (plaintext, including real users' passwords). The file's own comment calls this a simplification. Same key names as the web's `localStorage`.

**Images** (`Views/Components/AsyncRemoteImage.swift`)
- URL resolution: `http(s)://…` used as-is; anything else is treated as a path and prefixed with `APIConfig.baseURL` (leading `/` added if missing). This is how `/resorts/x.jpg`, `/homebackground.jpg`, `/api/hotels/img/<file>.jpg` and `/api/hotels/image?src=…` load.
- `ImageLoader` actor: separate `URLSession` (12 connections/host, 20 s timeout, `URLCache` 32 MB memory / 128 MB disk, policy `.returnCacheDataElseLoad`), `NSCache` of 200 decoded images, in-flight de-duplication. No auth header. Failure or empty URL -> placeholder icon. Because of the cache policy an image whose bytes change under the same URL is not refetched; rename the file instead (done for Alta Snowbird, `../skifinder/docs/ops/DEBUG_LOG.md`).

**Endpoints the app calls**

| Method + path (under base URL) | Query / body sent | Auth header | Swift symbol | Caller |
|---|---|---|---|---|
| POST `/api/auth/register-anonymous` | none | no | `AuthManager.registerAnonymous()` | `ensureToken()` (startup, logout, 401 recovery) |
| POST `/api/auth/login` | form `username`, `password` | no | `AuthManager.login`, `loginStored` | `LoginView`; `ensureToken()` |
| POST `/api/auth/register` | JSON `{email, password, name}` | no | `AuthManager.register` | `RegisterView` |
| GET `/api/auth/me` | — | yes | `AuthManager.refreshUser` | bootstrap, after login/register |
| DELETE `/api/account` | — | yes | `API.Account.delete` | `AuthManager.deleteAccount` <- `DeleteAccountView` |
| GET `/api/resorts` | `sort=-rating&limit=100` | yes | `API.Resorts.list` | `ResortStore.loadAll` |
| GET `/api/resorts` | `location=<resort.location>` | yes | `API.Resorts.list` | `ResortDetailView.load` (related) |
| GET `/api/resorts/{id}` | — | yes | `API.Resorts.get` | `ResortDetailView.load` |
| GET `/api/resorts/{id}/sub` | — | yes | `API.Resorts.subResorts` | `ResortDetailView.load` |
| GET `/api/favorites` | — | yes | `API.Favorites.list` | `FavoriteStore.refresh` |
| POST `/api/favorites` | JSON `{resort_id}` | yes | `API.Favorites.create` | `FavoriteStore.toggleThrowing` |
| DELETE `/api/favorites/{id}` | — | yes | `API.Favorites.delete` | `FavoriteStore.toggleThrowing` |
| GET `/api/itineraries` | — | yes | `API.Itineraries.list` | `ItineraryStore.refresh` |
| POST `/api/itineraries` | JSON `ItineraryWrite` | yes | `API.Itineraries.create` | `ItineraryStore.createThrowing` |
| PATCH `/api/itineraries/{id}` | JSON `ItineraryWrite` (all fields) | yes | `API.Itineraries.update` | `ItineraryStore.updateThrowing` |
| DELETE `/api/itineraries/{id}` | — | yes | `API.Itineraries.delete` | `ItineraryStore.delete` |
| POST `/api/feedback` | JSON `{feedback_type, title, description, email}` | yes | `API.Feedback.create` | `FeedbackView` |
| GET `/api/weather/{resort_id}` | — | yes | `API.Weather.get` | `WeatherCard` |
| GET `/api/places/{resort_id}` | — | no | `API.Places.list` | `NearbyPlaces.load` |
| GET `/api/places/{resort_id}/more` | `kind=hotels\|restaurants`, `offset=<int>`, `limit=<int>` | no | `API.Places.more` | `NearbyPlaces.loadMore` |
| GET `/api/hotels/{resort_id}`, `/more` | `start=<int>` | no | `API.Hotels.list` / `.more` | none since 2026-12-07 (App Store builds before the places map still call them) |
| GET `/api/airease/search` | `departure_code, arrival_code, date, cabin, adults, children, currency=USD` | no | `API.Airease.search` | `FlightOptions.search` |
| POST `/api/llm/invoke` | JSON `{prompt, response_json_schema}` | yes | `API.LLM.invoke` | `AiRecommendationsView`, `ItinerarySuggestionsView` |
| GET `/homebackground.jpg` | — | no | `AsyncRemoteImage` | `HeroSection` |
| GET `<image_url>` from resorts, sub-resorts, hotels | — | no | `AsyncRemoteImage` | cards, detail, compare, hotels |

**Wrapped in Swift but never called**: `API.Resorts.allSubResorts()` (`GET /api/resorts/sub/all`, `Endpoints.swift:20`), `AuthManager.updateMe` (`PATCH /api/auth/me`, `AuthManager.swift:127`).
**Backend endpoints with no iOS reference at all**: `GET /api/health`, `POST /api/auth/login-json`, `POST /api/account/delete`, `GET /api/airease/resorts`, `GET /api/crowd/{resort_id}`, `/static/*`. (`/api/hotels/image` and `/api/hotels/img/*` are only reached indirectly through `image_url` values.)

## 8. Models

"Required" = non-optional with synthesized `Codable`; a missing key, `null`, or wrong type throws and fails the whole enclosing response.

| Swift type (file) | Backend schema | Required keys | Optional / defaulted | Ignored backend fields |
|---|---|---|---|---|
| `Resort` (`Models/Resort.swift`) | `ResortOut` | `id, name, location, country, rating, price_range, image_url, description, elevation_peak, elevation_base, annual_snowfall, skiable_terrain, total_runs, beginner_runs, intermediate_runs, advanced_runs, lifts, best_for, amenities, website, booking_url, latitude, longitude, timezone, airport_code, airport_name, airport_latitude, airport_longitude` | `description_zh` | none (extra keys are ignored) |
| `SubResort` (same file) | `SubResortOut` | all 8 keys | — | — |
| `Favorite` (`Models/Entities.swift`) | `FavoriteOut` | `id, user_id, resort_id, created_date` | — | — |
| `Itinerary` | `ItineraryOut` | `id, user_id, title, description, start_date, end_date, status, resorts, created_date` | — | — |
| `ItineraryWrite` (encode only) | `ItineraryCreate` / `ItineraryUpdate` | — | — | — |
| `FeedbackOut` | `FeedbackOut` | all 6 keys (response is decoded, then discarded) | — | — |
| `WeatherResponse` / `WeatherData` | same names | `data`, `data.conditions` | `temperature, snowfall, windSpeed, humidity, uvIndex, dailySnowfall, lastUpdated` | `weatherCode` |
| `UserAccount` | `UserOut` | `id, email, name, language, role, is_anonymous (Int), created_at` | — | — |
| `AuthTokenResponse` | `TokenResponse` | `access_token, user_id` | `token_type` | `user` (iOS re-fetches `/auth/me`) |
| `AnonymousTokenResponse` | `AnonymousRegisterResponse` | `access_token, user_id, email, password` | — | `token_type` |
| `HotelsResponse` (`Models/Hotel.swift`) | untyped dict | `resort_id, count, hotels` | `next_start` | — |
| `PlacesResponse` (`Models/Hotel.swift`) | untyped dict | `resort_id, hotels, restaurants` | `has_more` (dict kind → bool) | `center` |
| `PlacesMoreResponse` (`Models/Hotel.swift`) | untyped dict | `places` | `next_offset, has_more, limited` | `resort_id, kind` |
| `Hotel` | untyped dict | `resort_id` only | `id` (Int, String or null), every other field defaults to `""`/`0` | `type` is decoded but unused (the backend's fallback `search_link` card renders as a normal row) |
| `AireaseSearchResponse` / `AireaseFlight` (`Models/AireaseFlight.swift`) | AirEase pass-through | none | everything; each list entry may be flat or `{ "flight": {…} }`; `flights` missing -> `[]` | `message` and any other keys |
| LLM response | arbitrary JSON | top level must be a JSON **object** (`[String: JSONValue]`) | all keys | — |

Notes
- `Resort.timezone` is required but never read by any view. `elevation_*`, run counts, `lifts`, `annual_snowfall`, `skiable_terrain` are `Int`: fractional values would fail decoding.
- `best_for`, `amenities`, `highlights` are `[JSONValue]`; only string elements are used (`asStringList`).
- `Itinerary.resorts` is `[JSONValue]`; `resortEntries` keeps only objects with string `resort_id` and `resort_name` (`days` defaults to 1, accepts int/double/numeric string).
- `JSONValue` (`Models/JSONValue.swift`): `string|int|double|bool|array|object|null` with `stringValue/intValue/doubleValue/arrayValue/objectValue` accessors.
- `AireaseFlight`, `AireaseFlightEntry`, `AireaseSearchResponse` have empty `encode(to:)` (decode-only).

## 9. State management — `State/Stores.swift`

| Object | Owns | Loading / refresh | Notes |
|---|---|---|---|
| `ResortStore` | `resorts: [Resort]`, `isLoading`, `error` | `loadAll()` = `GET /resorts?sort=-rating&limit=100`, de-duplicated by id. Called at startup, on pull-to-refresh (Home, Explore), and whenever a screen finds the catalog empty (RootView account change, Favorites, AI picks) | Single source for Home, Explore, Globe, Compare, Favorites, itinerary chips, AI prompts. On failure the old list is kept and `error` is set but never shown. Hard cap of 100 resorts (catalog is 74 today) |
| `FavoriteStore` | `favorites: [Favorite]`, `isLoading` | `refresh()` at startup, on account change, on Favorites appear/pull, Home/Explore pull. `toggleThrowing` updates the array after the server confirms (no optimistic update) | `clear()` on account change. `refresh()` failures are only printed |
| `ItineraryStore` | `itineraries: [Itinerary]`, `isLoading` | `refresh()` on account change and on `ItineraryView` appear; create inserts at index 0; update replaces in place; delete removes after server success | `delete` failures are only printed |
| `AuthManager.shared` | `user`, `isLoading` (never set), `authEpoch`, `currentToken` | see 6.11 | singleton, also injected as env object |
| `LanguageManager.shared` | `current: Language` | persisted on change | singleton, also injected |
| `TabRouter` / `NavRouter` (`RootView.swift`) | tab selection + reset epoch / per-tab path | — | created by `RootView` / each `NavStack`, injected as env objects |

Injection: `@StateObject` in `SkiFinderIOSApp` -> `.environmentObject`. Some views also observe the singletons directly (`NavStack`, `FavoriteHeartButton` use `AuthManager.shared`). There is no disk cache: every cold start refetches everything; offline cold start shows an empty app. Per-screen data (weather, hotels, flights, sub-resorts, related, AI results) lives in view `@State` and is fetched once per view instance (guards exist specifically to keep scroll position stable on pop-back).

## 10. Localization

- Languages: `en`, `zh-TW` (`Language` enum). `Language.upcoming` is a display-only list of 11 "coming soon" names mirroring the web selector.
- Strings: two Swift dictionaries in `Localization/Strings.swift` (`Strings.en`, `Strings.zhTW`), 307 keys each, identical key sets. Lookup falls back zh-TW -> en -> the key itself. Call sites use `language.t("key")` on the injected `LanguageManager` so views re-render on change. No `.strings`/String Catalog files are used.
- Vocabulary map `Strings.zhTerms` (about 170 entries): English -> Traditional Chinese for price labels, continents, countries, amenities and best-for tags; accessed with `language.term(english)`; unknown terms pass through in English. It must track the backend seed vocabulary by hand.
- Data localization: only `Resort.description_zh`. Resort names, locations, sub-resort text, weather conditions, hotel data and flight data are shown as received.
- Selection / persistence: `UserDefaults` key `skifinder_language` (default `en`, independent of device language). The setter also overwrites `AppleLanguages` with `en` or `zh-Hant` so MapKit labels and system controls follow the app. Not synced to the backend (`user.language` is never read or written; the web does call `PATCH /auth/me`).
- AI text is regenerated on language change (prompt carries a language instruction).
- Adding a string: add the key to **both** `en` and `zhTW` in `Strings.swift`, use `language.t("section.key")`; mirror the key in the web's `../skifinder/src/components/LanguageContext.jsx` if the feature exists there. Dynamic keys in use: `flights.<cabin>`, `itinerary.status.<status>`, `hotels.sort*` via `SortKey.localeKey`.
- Hardcoded (not localized): "Nonstop"/"N stops" in `FlightOptions.swift:288` (keys `flights.nonstop`/`flights.stops` exist but are unused), "COMING SOON" (`MoreView.swift:60`), "Coming soon" (`LanguageMenu.swift:18`), nav title "Ski Finder", unit suffixes. About 30 keys are defined but unused (e.g. `detail.localTime`, `detail.airport`, `weather.unknown`, `ai.refresh`, `footer.copyright`).

## 11. Design system

There is no theme layer; views use system colors and SF Symbols directly.
- `UI/EarthTones.swift`: `Color.terracotta` (#A8593F, globe markers) and `Color.terracottaLight` (#C97B5C, currently unused in views). The same RGB is duplicated as a `UIColor` literal in `ResortGlobe.swift:153`.
- `AccentColor` asset (blue) drives primary buttons; other accents are literal system colors (orange = flights, pink = hotels/favorites, purple = AI, cyan = map).
- Shared components (`Components/Badges.swift`): `PriceBadge` (opaque tier-coloured chip: budget green, moderate blue, premium purple, luxury orange, else grey), `StarRating`, `Tag`.
- Card convention: `Color(.secondarySystemBackground)` in a `RoundedRectangle` (radius 12-18), full-width with `.frame(maxWidth: .infinity, alignment: .leading)`.
- Dynamic Type is pinned to `.large`; dark mode is supported implicitly through system colors (the hero uses fixed black/white text).

## 12. Web <-> iOS parity

Web column is based on a skim of `../skifinder/src/pages`, `src/components/resorts`, `src/lib` and `src/api/base44Client.js`; see the web spec for detail.

| Feature | Web | iOS | Differences |
|---|---|---|---|
| Home (hero, featured, CTAs) | yes | yes | Web fetches top 6 separately; iOS slices the catalog |
| Explore filters | yes | yes | Same continent map, J-Pow list, thresholds, limit 100 |
| Resort card | yes | yes | Web card also shows live temperature, difficulty badge, AirEase link; iOS shows description, peak, runs |
| Resort detail access | login required (guest sees a gate) | open to guests | Behavioural divergence |
| Detail: stats, trails, amenities, description_zh, included resorts, related | yes | yes | — |
| Detail: local time, nearest-airport line | yes | no | iOS decodes `timezone` but does not use it |
| Detail: photo gallery (`resortGallery.js`) | yes | no | Web-only data module |
| Detail: ski-area section (`skiAreas.js`) | yes | no | Web-only data module |
| Weather card | yes | yes | Web localizes conditions via WMO code table; iOS shows the English label |
| Crowd level (`/api/crowd`) | yes (Explore3D panel) | no | — |
| Flights | yes | yes | Web: arrival-airport selector with alternates (`altAirports.js`); iOS: primary airport only, plus city-name autocomplete (`AirportCatalog`) the web lacks |
| Hotels and restaurants map | yes | yes | Same data, load-more and pin tags; web shows the card on hover and hides it on leave, iOS on tap |
| Resort map | Cesium globe + 2D tab | MapKit 3D/2D | Different engines and imagery |
| Global map | Cesium + Google 3D tiles, Leaflet 2D, status colours, Street View, crowd | MapKit `Map` | iOS has search fly-to and country picker only |
| Compare | yes | yes | Layout differs (table vs cards) |
| Favorites | yes | yes | iOS blocks guests with a login prompt; web gating not verified here |
| Itineraries | yes | yes | Web warns guests; iOS adds duplicate-title check, day-allocation cap, unsaved-changes prompt |
| AI recommendations | yes | yes | Same prompt shape and schema |
| AI itinerary suggestions | yes | yes | Both send 10 resorts; iOS sends the 10 top-rated, web sends the first 10 of an unsorted list |
| Feedback | yes | yes | Same types |
| Login / register | yes (+ login modal) | yes | Web uses the `user` in the token response; iOS calls `/auth/me`. Web form-encodes credentials correctly; iOS does not (section 14) |
| Forgot password | not found in web login page | mailto link | — |
| Account deletion | no in-app call found (support page points to the app) | yes | — |
| Language | en, zh-TW, synced to `PATCH /auth/me` | en, zh-TW, local only | Same "coming soon" list |
| Amenity / tag translation | not translated (per QA notes) | `zhTerms` map | iOS-only |

**Hand-synced duplicates (change both platforms, or the listed side only)**

| Data | iOS location | Web location |
|---|---|---|
| Country -> continent map, continent list | `Views/ExploreView.swift:20-29` | `src/pages/Explore.jsx:57` |
| J-Pow resort names (matched by exact `name`) | `Views/ExploreView.swift:16-18` | `src/pages/Explore.jsx:33` |
| Difficulty thresholds (0.4 / 0.4 / 0.3) | `Views/ExploreView.swift:45-55` | `src/pages/Explore.jsx:112-114`, `src/lib/utils.js:121-123` |
| UI strings | `Localization/Strings.swift` | `src/components/LanguageContext.jsx` |
| Coming-soon language names | `State/LanguageManager.swift:17-20` | `src/components/LanguageSelector.jsx` / `LanguageContext.jsx` |
| LLM prompts + response schemas | `AiRecommendationsView.swift:157-190`, `ItinerarySuggestionsView.swift:186-226` | `src/pages/AiRecommendations.jsx`, `ItinerarySuggestions.jsx` |
| AirEase link formats, default departure `HKG`, cabin values, +30-day default | `AireaseButton.swift`, `FlightOptions.swift`, `ResortDetailView.swift:207` | `FlightOptions.jsx`, `ResortDetail.jsx`, `ResortCard.jsx` |
| Feedback types, price tiers | `FeedbackView.swift:25-28`, `Badges.swift` | `Feedback.jsx`, `ResortCard.jsx` |
| Storage key names (`skifinder_token/email/password`) | `AuthManager.swift:20-22` | `src/api/base44Client.js` |
| Amenity / best-for / country zh vocabulary | `Strings.zhTerms` | none (iOS only; tracks `backend/seed.py`) |
| Departure airport catalog | `FlightOptions.swift` `AirportCatalog` | none (iOS only) |
| Ski-area groupings, alternate airports, galleries, WMO zh labels | **not present on iOS** | `src/lib/skiAreas.js`, `altAirports.js`, `resortGallery.js`, `weather.js` |

New resorts need no iOS change: they arrive through the API (subject to the 100-row cap and the hand-synced lists above).

## 13. Backend contract dependencies (regression checklist)

A backend change must not break any of the following.

1. **Anonymous bootstrap**: `POST /api/auth/register-anonymous` (no body) returns 2xx JSON with string `access_token`, `user_id`, `email`, `password`. If this fails, no authenticated request can be made and the app is empty.
2. **Form login**: `POST /api/auth/login` accepts `application/x-www-form-urlencoded` `username` + `password`; returns `access_token` and `user_id`; wrong credentials return **401** (iOS maps 401 to a localized message, and relies on it to fall back to a new guest account).
3. **Register**: `POST /api/auth/register` accepts JSON `{email, password, name}` (name may be `""`); same response keys; errors carry a string `detail` (e.g. 409).
4. **`GET /api/auth/me`** returns all of `id, email, name, language, role, is_anonymous, created_at`, with `is_anonymous` as an **integer** (0/1). Changing it to a boolean, or dropping any key, makes every user appear as a guest.
5. **Any authenticated endpoint returns 401 for an expired/invalid token** (not 403); iOS re-authenticates and retries once on 401 only.
6. **`GET /api/resorts`**: JSON array; honours `sort=-rating`, `limit=100`, and exact-match `location=`; every element contains every required `Resort` key from section 8 with the stated types (ints integral, `best_for`/`amenities` arrays, none `null`). One bad row or one removed key (including the unused `timezone`) empties the whole app. `description_zh` may be absent or empty.
7. **`GET /api/resorts/{id}`** same object shape; **`GET /api/resorts/{id}/sub`** array with all 8 `SubResort` keys.
8. **Favorites**: list returns `[{id, user_id, resort_id, created_date}]`; POST `{resort_id}` returns the same object (idempotent return of the existing row is relied on); DELETE returns 2xx/204.
9. **Itineraries**: objects contain `id, user_id, title, description, start_date, end_date, status, resorts, created_date`, none `null`; `resorts` is an array of `{resort_id, resort_name, days}`; dates are `yyyy-MM-dd` strings; POST and PATCH return the full object; PATCH accepts the full write body; title limit stays >= 120 (client cap) and description limit >= 500.
10. **Feedback**: POST accepts the four-field body and returns an object with `id, feedback_type, title, description, email, created_date`.
11. **Weather**: `{ "data": { "conditions": <string>, …numeric-or-null fields } }` with camelCase keys `temperature, windSpeed, humidity, uvIndex, dailySnowfall, lastUpdated`. `data` and `conditions` must never be null/missing. Units assumed: C, km/h, %, cm.
12. **Hotels**: `{resort_id, count, hotels: [...], next_start?}`; each hotel has string `resort_id`; `/more?start=` returns an **empty `hotels` array** when exhausted (this is the only end-of-list signal) and `next_start`; both endpoints must stay callable without an Authorization header. `image_url` may be absolute or a path relative to the site origin.
    **Places** (`GET /api/places/{resort_id}`): `{resort_id, hotels: [...], restaurants: [...]}` with both arrays always present (empty when nothing is stored); `has_more` is optional. `GET /api/places/{resort_id}/more`: `{places: [...]}` always present, the rest optional. Items use the hotel shape, every field optional except `resort_id`; `id` may be a string such as `live:<place_id>`. Both must stay callable without an Authorization header.
13. **AirEase search**: accepts `departure_code, arrival_code, date (yyyy-MM-dd), cabin (economy|business|first), adults, children, currency`, without auth; response has `flights` as an array of flat objects or `{flight: {...}}` wrappers with camelCase keys (`flightNumber, airline, airlineCode, aircraftModel, departureAirportCode, arrivalAirportCode, departureTime, arrivalTime, durationMinutes, stops, price`). Errors should carry a human-readable string `detail` (it is shown to the user verbatim).
14. **LLM**: `POST /api/llm/invoke` accepts `{prompt, response_json_schema}` and returns a JSON **object** whose top-level keys follow the schema (`recommendations[].resort_id/match_score/reason`, `summary`; `title/description/resorts[].name/days/reason/summary`). `resort_id` values must be catalog ids; itinerary `name` values should equal catalog names. Response time must stay under the 30 s request timeout. Guest tokens must remain authorized.
15. **Account deletion**: `DELETE /api/account` returns 2xx for an authenticated non-guest user and invalidates the account.
16. **Static assets at the site origin**: `/homebackground.jpg`, every `image_url` path (`/resorts/*.jpg`), `/api/hotels/img/*.jpg`, `/api/hotels/image?src=`, all fetchable without auth. Replacing an image in place will not reach existing installs (client cache); publish under a new filename.
17. **Error body convention**: `{"detail": "<string>"}` for user-facing errors.
18. Field values the client switches on: `price_range` in `budget|moderate|premium|luxury`; `status` `planned|booked|completed` (others display capitalized); `country` strings must match the continent map; J-Pow resorts are matched by exact `name`.

## 14. Known gotchas, past bugs & tech debt

**Open defects / risks (found by reading the code; none runtime-tested)**

| # | Issue | Where | Status |
|---|---|---|---|
| 1 | Form login body is built with `addingPercentEncoding(.urlQueryAllowed)`, which leaves `+`, `&`, `=` unescaped. An email containing `+` (allowed by the client regex) or a password containing `+`/`&`/`=` registers fine (JSON) but cannot log in; after the token expires (backend default lifetime is 7 days, `config.py` `access_token_expire_minutes`) the stored-credential login also fails and the user is silently replaced by a new guest account. The web uses `URLSearchParams` and is unaffected. Fix: encode properly or switch to `POST /api/auth/login-json` | `Networking/AuthManager.swift:70,143,171-173` | verified by reading |
| 2 | LLM failures are swallowed: the `catch` only prints, so a timeout, 502 or non-object response leaves the screen unchanged with no message (the visible `ai.error` is only set when the catalog is empty). Contradicts the QA batch-3 note | `Views/AiRecommendationsView.swift:203-205`, `Views/ItinerarySuggestionsView.swift:238-240` | verified |
| 3 | The login sheet opened from a favorite heart wraps `LoginView` in a bare `NavigationStack` with no `navigationDestination(for: AppRoute.self)`, so its "Create one" link has no destination | `Views/Components/ResortCard.swift:120-124`, `Views/AuthViews.swift:55` | verified by reading; effect suspected |
| 4 | Flight date is formatted in UTC from a local `Date`; near the start/end of the local day the date sent to the API (and to the AirEase link) can differ by one day from the date shown in the picker | `Views/Components/FlightOptions.swift:28-34` | suspected (depends on time of day / time zone) |
| 5 | `refreshUser()` sets `user = nil` on any error and is only called at launch and after login/register. After an offline or failed `/auth/me` at launch, a signed-in user is treated as a guest (login prompts on hearts, More shows "Log in") until relaunch, although the token still works | `Networking/AuthManager.swift:118-125`, `SkiFinderIOSApp.swift:29-33` | verified by reading |
| 6 | After a 401 recovery that ends in a new anonymous account, `auth.user` is not refreshed, so the UI can show the old account while requests run as a guest | `Networking/APIClient.swift:94-99`, `AuthManager.swift:40-51` | suspected |
| 7 | Catalog request is capped at `limit: 100`; resorts beyond 100 would silently not exist on iOS (also invisible in Favorites) | `State/Stores.swift:13` | verified (74 resorts today) |
| 8 | Itinerary update always sends `status: "planned"`, overwriting any other status | `Views/ItineraryView.swift:327` | verified |
| 9 | `DateFormatter` with `yyyy-MM-dd` and no fixed locale/calendar; on devices using a non-Gregorian calendar the saved itinerary dates and the AI prompt date may be wrong | `Views/ItineraryView.swift:359-367`, `Views/ItinerarySuggestionsView.swift:178` | suspected |
| 10 | 422 validation errors display as "HTTP 422" because only string `detail` is parsed | `Networking/APIClient.swift:102-103` | verified |
| 11 | Flight times are converted to the device time zone when the ISO string has an offset, and shown raw when it does not parse; price is always prefixed with `$` | `Views/Components/FlightOptions.swift:291,308-317` | verified code; real payload format not checked |
| 12 | Hotel names containing `&` truncate the Google Maps query (same weak encoding as #1) | `Views/Components/NearbyPlaces.swift` (`Hotel.mapsURL`) | verified by reading |

**Security / hygiene debt**
- JWT and plaintext password in `UserDefaults` (`AuthManager.swift:20-28,80-82`); should be Keychain.
- `NSAllowsArbitraryLoads = true` in a production build (`Info.plist:5-9` and build settings) although the API is HTTPS.
- Every logout, account deletion and fresh install creates a new anonymous user row server-side (`AuthManager.swift:58-64`).
- Dead code: `MapKitView` (`ResortDetailView.swift:238-255`), `API.Resorts.allSubResorts`, `AuthManager.updateMe`, `tr()` (`LanguageManager.swift:69`), `AuthManager.isLoading`, `Color.terracottaLight`, about 30 unused strings.
- No tests, no error surface for catalog/favorites/itinerary load failures (only `print`), no offline cache.
- Public endpoints are sent with a Bearer token and gated on token bootstrap (`APIClient.swift:70`).

**Invariants established by past bug fixes (do not regress)** — details in `DEBUG.md` and `QA_BUGFIX*.md`
- One navigation mechanism only: bound `NavRouter.path` (`RootView.swift:74-83`); resort cards are `Button`s (`ResortCard.swift:6-10`). (Batches 1, 3, 11)
- `AsyncRemoteImage` images use `.allowsHitTesting(false)` + `contentShape`: `.clipped()` does not clip hit-testing and oversized photos stole taps (`AsyncRemoteImage.swift:33-47`; batch 10).
- `ResortGlobeCard` must keep `.id("\(is3D)-\(language)")` (`ResortGlobe.swift:184-190`); the coordinator frames the camera once, from `layoutSubviews` via `FramingMapView`, because `mapViewDidFinishLoadingMap` does not fire on cached tiles (batch 9).
- Detail-page children load once (`ResortDetailView.load` guard, `WeatherCard`, `NearbyPlaces.hasLoaded`) so content height is stable and scroll position restores after pop (batches 1, 9, 10). Cancelled loads reset their flag instead of showing an error.
- Date pickers are bounded (itineraries today…+10 y, flights today…+331 d) and the end range's lower bound is clamped; an inverted `ClosedRange<Date>` crashes (`QA_BUGFIX_ITINERARY_DATE_CRASH_2026-07-03.md`).
- `lineLimit(6, reservesSpace: true)` on the AI prefs field instead of a ranged limit (SwiftUI mis-measures ranged vertical `TextField`s in a `Form`; `ItinerarySuggestionsView.swift:76-84`).
- Account change clears and refetches user-scoped stores (`RootView.swift:62-70`); favorites screen reloads an empty catalog (batch 1 bugs 8-10).
- Favorites require a non-guest account everywhere via `FavoriteHeartButton` (batch 3).
- `TabRouter.open` for explicit cross-tab jumps (batch 12); `authEpoch` pop-to-root after sign-in (batch 5).
- `ResortStore` de-duplicates by id to avoid colliding `ForEach` identities (batch 10).
- Language: `AppleLanguages` override + map `.id(language)`; already-cached map tiles keep their label language until relaunch (batch 2).

**Platform limits noted by QA**: MapKit serves AutoNavi tiles in the China region and has no 3D terrain in some regions (map looks flat); the map credit string is deliberately provider-neutral. Hotel photos depended on ephemeral Google URLs until the backend began serving `/api/hotels/img/*` (`../skifinder/docs/ops/DEBUG_LOG.md`, 2026-08-19).

## 15. Change checklist

**Adding / changing a resort field**
1. Backend schema first (`../skifinder/backend/SPEC.md`).
2. Add the property to `Resort` (`Models/Resort.swift`). Make it **optional** (or give it a custom decoder default) unless every row is guaranteed to carry it; a required key that is missing breaks the whole catalog for every installed version.
3. Never remove or rename an existing key that shipped builds require (section 8) — old App Store builds cannot be patched.
4. Use it in the views; if it feeds the AI prompt, update `AiRecommendationsView` / `ItinerarySuggestionsView` and the web prompts.
5. New amenity / best-for / country values: add to `Strings.zhTerms`; new countries also go into the continent map on both platforms.

**Adding an endpoint**
1. Add a typed wrapper in `Networking/Endpoints.swift` (`authenticated: false` only if the backend route is public and should work before bootstrap).
2. Add a model with lenient decoding for anything not schema-validated by the backend.
3. Call it from a store (shared, user-scoped data) or view `@State` (screen-local data); surface errors instead of `print`.
4. Update the endpoint table in section 7 and the checklist in section 13.

**Adding a screen**
1. Add a case to `AppRoute` and to the `switch` in `NavStack` (`Views/RootView.swift:96-110`).
2. Navigate with `NavigationLink(value:)` or `nav.push(...)`; add an entry point in `MoreView` or a tab in `RootView` (`AppTab`).
3. Add the `LanguageMenu` toolbar item and nav title key for consistency; use `@EnvironmentObject` for stores.
4. If the screen is user-scoped, make sure its data is cleared on account change (`RootView.swift:62-70`).
5. Update the parity matrix (section 12) and the web app if parity is required.

**Adding a string**: both tables in `Strings.swift`, same key in the web `LanguageContext.jsx` when shared.

**Changing the catalog (new resort, rename, new image)**: no iOS release needed; check the J-Pow name list, continent map, `zhTerms`, the 100-row cap, and use a new image filename when replacing artwork.

**Releasing**: bump version/build, confirm `SkiFinderAPIBaseURL` is `https://skifinder.ai`, archive scheme `SkiFinderAI`, re-test the account-deletion flow and guest bootstrap against production.

---

## Addendum (2026-12-03): banned accounts

The backend can now disable an account (`users.is_banned`, set from the operations dashboard —
see `../skifinder/backend/SPEC.md` §7). No client change was needed and none was made. What the iOS client does,
verified by reading the code and by a production test:

1. A request with the banned account's token gets **401**.
2. `Networking/APIClient.swift` (401 retry) and `Networking/AuthManager.swift` (`ensureToken`: `loginStored` → `registerAnonymous`) retries the stored login, which is refused with **403**
   `{"detail": "This account has been disabled"}`.
3. The stored login having failed, the client creates a fresh guest account and carries on.

So a banned user is silently moved to a guest session: the app keeps working, the banned
account's favourites and itineraries are no longer reachable. An explicit sign-in with the banned
address shows the server's message. If this fall-back code is ever changed, re-test a ban.

