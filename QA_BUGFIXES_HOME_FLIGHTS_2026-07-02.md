# SkiFinderIOS — QA Bug Fixes: Home / AI / Itinerary / Flights / i18n (2026‑07‑02)

Third batch — 10 QA‑reported bugs spanning Home, AI recommendations, Itinerary, favorites,
flights, and Chinese localization. All are **local iOS changes** (ship with the next Xcode
archive; nothing deployed). Built with scheme `SkiFinderAI` → **BUILD SUCCEEDED**, installed
& launched on the simulator.

> Note: this QA pass was run on a build **predating the earlier two batches**, so a couple of
> items (bug 9) were already fixed, and bugs 4/5 revealed the favorite login‑gate is *desired*
> (an earlier batch had removed it) — now re‑added and made consistent.

| # | Bug | Status |
|---|-----|--------|
| 1 | AI "Get Recommendations" does nothing | ✅ Fixed |
| 2 | Editing itinerary start date > end date → list shows start > end | ✅ Fixed |
| 3 | Featured "View All" opens the first resort (Zermatt), not all | ✅ Fixed |
| 4 | Favorite prompt's "Log In" button doesn't open the login page | ✅ Fixed |
| 5 | Guests are blocked on Home but can favorite on the detail page | ✅ Fixed |
| 6 | Flight search accepts a past date | ✅ Fixed |
| 7 | Departure field can't take a Chinese/English city name → auto code | ✅ Fixed |
| 8 | New itinerary: changing start year to 2027 saves end as 2026 | ✅ Fixed (same as #2) |
| 9 | Explore: tapping the search box navigates to a resort | ✅ Already fixed (batch 1) |
| 10 | Chinese mode still shows English resort descriptions | ✅ Fixed |

---

## Bug 1 — AI "Get Recommendations" does nothing
**Repro:** Home → AI → set filters → Get Recommendations → no response.

**Root cause:** Two silent failure paths — the button is `disabled` until the resort catalog
loads (empty after an offline start), and any LLM/network error was swallowed by a bare
`print` in `catch`, so a failed call showed nothing.

**Fix:** `AiRecommendationsView` now loads the catalog on appear if empty, and surfaces a
visible error (new `ai.error` string) on failure or when preferences can't be analyzed.
- `SkiFinderIOS/Views/AiRecommendationsView.swift`

---

## Bugs 2 & 8 — Itinerary end date doesn't follow the start date
**Repro 2:** Edit an itinerary, push start date past the end date, Update → the list shows
start > end. **Repro 8:** New trip, change start to 2027 → saved end stays 2026.

**Root cause:** The end `DatePicker`'s `in: startDate...` range constrains its *UI* but never
moves the bound `endDate` value — so when the start moved past the end, `endDate` stayed
behind and was saved as‑is.

**Fix:** `.onChange(of: startDate)` advances `endDate` to the start when it falls behind, and
`submit()` clamps `end = max(end, start)` as a guarantee on save.
- `SkiFinderIOS/Views/ItineraryView.swift`

---

## Bug 3 — Featured "View All" opens Zermatt instead of all resorts
**Repro:** Home → Featured resorts → View All → opens the first resort's detail.

**Root cause:** "View All" was a `NavigationLink` sitting among the featured card
`NavigationLink`s inside the Home `ScrollView`; a tap could be routed to the first card's
destination (Zermatt) — the classic NavigationLink‑in‑ScrollView tap‑steal.

**Fix:** "View All" now switches to the **Explore tab** (all resorts) via the tab router, and
the featured cards use programmatic navigation (`onTap` → `.navigationDestination(item:)`),
removing the ambiguity entirely.
- `SkiFinderIOS/Views/HomeView.swift`

---

## Bugs 4 & 5 — Favorite login gate (broken login button; inconsistent between screens)
**Repro 4:** Guest → Home → favorite → prompt → tap "Log In" → nothing happens.
**Repro 5:** Guest is blocked on Home but the **detail page** lets them favorite.

**Root cause:** The prompt's "Log In" button had an empty action, and the detail‑page heart
had no gate at all — so the gate was both broken and inconsistent.

**Fix:** New reusable **`FavoriteHeartButton`** encapsulates the gate: a guest tap shows the
"login required" prompt whose **Log In** button opens the login screen (as a sheet, which
dismisses itself on success); signed‑in users toggle normally. Used by **both** the resort
cards and the detail hero, so behavior is identical everywhere.
- `SkiFinderIOS/Views/Components/ResortCard.swift` (adds `FavoriteHeartButton`)
- `SkiFinderIOS/Views/ResortDetailView.swift` (hero uses it)

---

## Bug 6 — Flight search accepts a past date
**Repro:** Detail → Flights → pick a past date → still searches.

**Fix:** `search()` rejects a date before today with a clear message (new `flights.pastDate`).
The picker was already constrained to today+, so this guards the edge cases too.
- `SkiFinderIOS/Views/Components/FlightOptions.swift`

---

## Bug 7 — Departure can't be entered by city name (Chinese/English)
**Repro:** Detail → Flights → departure field → type a Chinese airport/city name → no code
autofill; only a 3‑letter code works. (The web client has the same limitation.)

**Fix:** Added a curated **`AirportCatalog`** (~90 major hubs + the app's ski regions) with
English *and* Traditional‑Chinese names. The departure field now accepts a city name or a
code; matches appear in a dropdown and fill the IATA code on tap. A directly‑typed 3‑letter
code still works.
- `SkiFinderIOS/Views/Components/FlightOptions.swift` (`Airport`, `AirportCatalog`, dropdown)

---

## Bug 9 — Explore search box navigates to a resort
Already fixed in the first batch: the Explore header (search + filters) was moved out of the
`ScrollView` and the cards became `Button`s (programmatic navigation), so tapping the search
box just focuses the field. No further change; verified in the current source.
- `SkiFinderIOS/Views/ExploreView.swift`, `SkiFinderIOS/Views/Components/ResortCard.swift`

---

## Bug 10 — Chinese mode shows English resort descriptions
**Repro:** Switch to 中文 → Featured resort → detail → most content is still English.

**Root cause:** The backend serves a `description_zh` field (and the web shows it in zh‑TW),
but the iOS `Resort` model didn't even decode it — the app always displayed the English
`description`.

**Fix:** Added `description_zh` to the iOS `Resort` model plus a `localizedDescription(_:)`
helper (Chinese in zh‑TW when present, else English), now used by the detail About section
and the resort cards — mirroring the web. Also fixed a pre‑existing Chinese typo in the flight
cabin labels ("谙" → "艙").
- `SkiFinderIOS/Models/Resort.swift`, `SkiFinderIOS/Views/ResortDetailView.swift`,
  `SkiFinderIOS/Views/Components/ResortCard.swift`, `SkiFinderIOS/Localization/Strings.swift`

> Scope note: like the web, only the resort *description* is translated. Short tags
> (best‑for, amenities) and the price label remain as the web presents them.

---

## Files touched
- `SkiFinderIOS/Views/AiRecommendationsView.swift` — Bug 1
- `SkiFinderIOS/Views/ItineraryView.swift` — Bugs 2, 8
- `SkiFinderIOS/Views/HomeView.swift` — Bug 3
- `SkiFinderIOS/Views/Components/ResortCard.swift` — Bugs 4, 5, 10 (`FavoriteHeartButton`)
- `SkiFinderIOS/Views/ResortDetailView.swift` — Bugs 5, 10
- `SkiFinderIOS/Views/Components/FlightOptions.swift` — Bugs 6, 7 (`AirportCatalog`)
- `SkiFinderIOS/Models/Resort.swift` — Bug 10 (`description_zh`, `localizedDescription`)
- `SkiFinderIOS/Localization/Strings.swift` — new strings + cabin typo fix

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**; installed & launched
  (Home renders, no crash).
- Most of these flows are tap‑driven; the iOS Simulator renders the app as a Metal surface
  (controls not exposed to host automation), so please spot‑check on device: AI Get button,
  itinerary start/end auto‑adjust, Featured "View All", the favorite login prompt → login,
  flight past‑date rejection, departure city autocomplete (try "香港"/"Geneva"/"gva"), and
  Chinese descriptions on resort cards/detail.
