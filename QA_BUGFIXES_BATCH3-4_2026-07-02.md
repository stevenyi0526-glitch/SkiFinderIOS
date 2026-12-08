# SkiFinderIOS — QA Bug Fixes: Batches 3 & 4 (2026‑07‑02)

Two more QA passes (10 + 10 bugs) across Home, Itinerary, AI, Flights, Nearby Hotels,
Resort detail, and the 3D globe. All **local iOS changes** (ship with the next Xcode
archive). Built with `SkiFinderAI` → **BUILD SUCCEEDED**, installed & launched.

> Note: this QA ran against a build **predating batches 1–2**, so a few items (e.g. Explore
> search‑box navigating, favorite login prompt) reflect behavior already changed since. The
> current build reconciles everything below.

---

## Batch 3

| # | Bug | Status |
|---|-----|--------|
| 1 | AI "Get recommendations" does nothing | ✅ Fixed |
| 2 | Editing itinerary start date leaves end < start | ✅ Fixed |
| 3 | Featured "View All" opens Zermatt, not all resorts | ✅ Fixed |
| 4 | Favorite prompt's "Log In" button does nothing | ✅ Fixed |
| 5 | Detail page lets guests favorite (should prompt login) | ✅ Fixed |
| 6 | Flight search accepts past dates | ✅ Fixed |
| 7 | Flight departure can't take a Chinese city name | ✅ Fixed |
| 8 | Creating itinerary: start‑year change, end stays 2026 | ✅ Fixed |
| 9 | Explore search box navigates to a detail page | ✅ Fixed (batch 1) |
| 10 | zh‑TW mode shows English resort description | ✅ Fixed |

**1 — AI recommendations no‑op:** the "Get" button is disabled until the resort catalog
loads, and failures were swallowed. Now the view loads the catalog on appear (`.task`) and
surfaces errors (`ai.error`). — `AiRecommendationsView.swift`
**2 & 8 — itinerary dates:** the end picker's `in:` range constrained its UI but never moved
the bound value, so pushing the start past the end left end < start. Added
`.onChange(of: startDate)` to advance the end, and a `max(end,start)` clamp on save. —
`ItineraryView.swift`
**3 — Featured "View All":** a `NavigationLink` sat among the featured card links and routed
the tap to the first card. Now switches to the **Explore tab**; featured cards use
programmatic navigation. — `HomeView.swift`
**4 & 5 — favorite login gate:** favorites require a signed‑in account. A reusable
`FavoriteHeartButton` shows the prompt **and** its "Log In" opens the login screen (sheet),
used by both the cards and the detail hero (previously the detail page let guests favorite).
— `ResortCard.swift`, `ResortDetailView.swift`
**6 — past flight date:** picker bounded to today+ and `search()` rejects past dates
(`flights.pastDate`). — `FlightOptions.swift`
**7 — departure by city name:** added an `AirportCatalog` (~90 hubs, English + 繁中) with a
suggestion dropdown — type "香港" / "Reno" / "HKG" and it fills the IATA code. —
`FlightOptions.swift`
**9 — Explore search navigation:** already fixed in batch 1 (fixed header outside the
scroll + Button‑based cards). Verified.
**10 — Chinese description:** the iOS `Resort` never decoded `description_zh` (which the
backend serves and the web uses). Added it + `localizedDescription(_:)`, used by the detail
About section and the cards. (Matching the web, only the description is translated; tags and
price stay as‑is.) — `Resort.swift`, `ResortDetailView.swift`, `ResortCard.swift`

---

## Batch 4

| # | Bug | Status |
|---|-----|--------|
| 1 | New itinerary: some content still English in zh mode | ✅ Fixed (status) / by‑design (names) |
| 2 | Nearby hotels: review count wraps to a new line | ✅ Fixed |
| 3 | Far‑future flight date → raw English server error | ✅ Fixed |
| 4 | Max system font: detail content overlaps/overflows | ✅ Fixed (pin + hardening) |
| 5 | Nearby hotel covers all fail → placeholder | ✅ Fixed (clean placeholder; root cause = ephemeral URLs) |
| 6 | Itinerary start/end date field names not showing | ✅ Fixed |
| 7 | Resort peak‑elevation stats not aligned | ✅ Fixed |
| 8 | 3D map flattens to 2D when zoomed | ✅ Improved (zoom clamp + pitch restore) |
| 9 | Credit says Apple Maps but tiles look like AutoNavi | ℹ️ Platform behavior (documented) |
| 10 | Offline: tapping favorite does nothing | ✅ Fixed |

**1 — itinerary localization:** the `planned` badge now localizes
(`itinerary.status.*`); date month names follow the app language via the `AppleLanguages`
pin (batch 2, applied at launch). Resort **names** stay in their original language (proper
nouns — the web doesn't translate them either). — `ItineraryView.swift`
**2 — hotel review count wrap:** the rating/price/distance chips now use
`.fixedSize(horizontal:)` + `.lineLimit(1)` so the count stays on one line. —
`NearbyHotels.swift`
**3 — far‑future date:** picker bounded to ~11 months and `search()` rejects too‑far dates
with a friendly message (`flights.dateTooFar`) instead of the API's raw error. —
`FlightOptions.swift`
**4 — max font overflow:** the app pins Dynamic Type to `.large` app‑wide (batch 1), so
system max font no longer enlarges the layout; the stats/date/hotel rows were additionally
hardened (`minimumScaleFactor`, single‑line, stacked rows). — `SkiFinderIOSApp.swift` (pin)
+ this batch's layout edits.
**5 — hotel images:** the stored Google `gps‑cs‑s` photo URLs are **ephemeral and have
expired** (verified: all return HTTP 400 regardless of size suffix / User‑Agent). Re‑seeding
would only get more expiring URLs. Client fix: a tasteful **bed** placeholder for
failed/empty loads instead of the generic mountain one. *Permanent fix (backend, out of
scope): proxy/cache the image bytes at seed time.* — `AsyncRemoteImage.swift`,
`NearbyHotels.swift`
**6 — date field labels:** two labelled pickers side‑by‑side squeezed the Chinese labels
into unreadable vertical text. Each date is now its own row: label + hidden‑label picker. —
`ItineraryView.swift`
**7 — stats alignment:** stat cells now share one height (`minHeight`) with single‑line,
auto‑scaling labels/values, so the two columns line up. — `ResortStatsView.swift`
**8 — 3D flattens on zoom:** MapKit auto‑flattens the pitch at globe scale. Now the 3D map
clamps the zoom range and restores a tilt if the pitch collapses, keeping the perspective. —
`ResortGlobe.swift`
**9 — map provider mismatch:** MapKit *is* Apple Maps, which sources its data from **AutoNavi
(高德)** for devices in the China region — so the credit is accurate even though the tiles
look like AutoNavi. There's no public MapKit API to change the tile provider; not a code
bug. (The resorts themselves are outside China; this is a device‑region effect.)
**10 — offline favorite:** the toggle swallowed errors. Added a throwing
`toggleThrowing`; `FavoriteHeartButton` now shows a **network error** alert
(`common.networkError`) when a toggle fails offline. — `Stores.swift`, `ResortCard.swift`

---

## Files touched (batches 3 & 4)
- `Models/Resort.swift` — description_zh + `localizedDescription`
- `Views/Components/ResortCard.swift` — `FavoriteHeartButton` (gate + login sheet + error), reactive heart, slimmer API
- `Views/Components/FlightOptions.swift` — airport autocomplete + `AirportCatalog`, date range/validation
- `Views/Components/NearbyHotels.swift` — bed placeholder, no‑wrap chips
- `Views/Components/AsyncRemoteImage.swift` — customizable placeholder
- `Views/Components/ResortStatsView.swift` — equal‑height, non‑wrapping cells
- `Views/Components/ResortGlobe.swift` — 3D framing + zoom clamp + pitch restore
- `Views/ItineraryView.swift` — date rows, end‑date follow, status localization
- `Views/AiRecommendationsView.swift` — error surfacing + catalog load
- `Views/HomeView.swift` — View‑All tab switch + programmatic featured cards
- `Views/ResortDetailView.swift` — gated hero heart, localized description
- `State/Stores.swift` — `toggleThrowing`, `clear()`
- `Localization/Strings.swift` — new keys (flights.dateTooFar, itinerary.status.*, ai.error, common.networkError/ok, flights.fromHint/pastDate)

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**; installed & launched (Home renders, no crash).
- Tap‑driven flows (favorites offline/login, flight autocomplete + date limits, itinerary
  dates, globe 3D zoom, hotel list) need a device spot‑check — the Simulator renders the app
  as a Metal surface, so host automation can't drive its controls.

## Known / out of scope
- **B4.5 hotel images** — permanent fix requires a backend image proxy (Google photo URLs are ephemeral).
- **B4.9 map tiles in China** — MapKit/Apple Maps uses AutoNavi data in the China region; no public API to override.
