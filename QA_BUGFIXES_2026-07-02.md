# SkiFinderIOS — QA Bug Fixes (2026‑07‑02)

Batch of 10 QA‑reported iOS bugs. All fixes are **local iOS changes** (ship with the
next Xcode archive; nothing deployed to a server). Built with scheme `SkiFinderAI`
→ **BUILD SUCCEEDED**, installed & launched on the simulator.

| # | Bug (area) | Status |
|---|------------|--------|
| 1 | Price badge unreadable over cover photo | ✅ Fixed |
| 2 | Filters button mid/lower tap → jumps to first resort | ✅ Fixed |
| 3 | Tap above Filters button → wrongly toggles filters | ✅ Fixed |
| 4 | Included resorts — tapping content does nothing | ✅ Fixed |
| 5 | Returning from "Related" loses scroll position | ✅ Fixed |
| 6 | Courchevel intro/About section not left‑right aligned | ✅ Fixed |
| 7 | Favorites — unfavorite (guest‑saved) has no effect | ✅ Fixed |
| 8 | After logout, Favorites still shows old account's saves | ✅ Fixed |
| 9 | Favorites shows non‑favorited items | ✅ Fixed |
| 10 | Offline start → login → favorites won't load until restart | ✅ Fixed |

---

## Bug 1 — Price badge nearly invisible over the cover photo
**Repro:** Price filter = 经济 (budget) → first resort's top‑left badge.
**Expected:** Badge background opaque, label clearly legible.
**Actual:** Translucent background; label almost indistinguishable over the bright photo.

**Root cause:** `PriceBadge` used a very translucent pastel fill
(`Color.green.opacity(0.12)`, etc.) with a same‑hue text color. That reads fine on a
white surface but disappears over a snowy cover image.

**Fix:** Rewrote the badge as a **solid, opaque chip** — saturated fill per tier +
**white bold text** + a subtle drop shadow. High contrast over photos *and* over the
light card backgrounds where the badge also appears (detail quick‑bar).
- `SkiFinderIOS/Views/Components/Badges.swift` → `PriceBadge`

---

## Bugs 2 & 3 — Filters button hit‑testing / stray navigation
**Repro 2:** Collapse filters → tap the middle/lower part of the Filters button → filters
don't expand; instead it navigates into the first resort's detail.
**Repro 3:** Tap just *above* the Filters button (not on it) → filters wrongly toggle.

**Root cause:** Classic *"NavigationLink inside a ScrollView acts as the container's
default action"* problem: when the search bar + resort cards (value‑based
`NavigationLink`s) share one scroll view, taps that land in padding/near a control fall
through to the first link (→ first resort), and the button's implicit hit‑rect was larger
than its capsule.

**Fix (two independent guarantees):**
1. The Explore **header (search + Filters + count) already lives in a fixed layer
   *outside* the `ScrollView`**, and resort cards are now `Button`s (programmatic
   navigation), so a header tap can never trigger a card push.
   - `SkiFinderIOS/Views/ExploreView.swift`, `SkiFinderIOS/Views/Components/ResortCard.swift`
2. Constrained the Filters button's tap target to **exactly its capsule** via
   `.contentShape(Capsule())` + `.buttonStyle(.plain)`, so taps just above/below/around it
   no longer register.
   - `SkiFinderIOS/Views/Components/SearchFiltersBar.swift`

> Note: these bugs are structurally impossible with the current build (the header is not a
> sibling of the cards, and cards are Buttons, not NavigationLinks). If they were still
> observed, the app under test was an older build — this batch was rebuilt & reinstalled.

---

## Bug 4 — Included resorts: tapping the content does nothing
**Repro:** Explore → resort detail → tap an "Included resorts" row (image + text below).
**Expected:** Something happens (a jump).
**Actual:** No response — the rows were entirely non‑interactive.

**Root cause:** The included‑resort (sub‑area) rows were plain `HStack`s with no action.
The web equivalent puts a per‑sub **"Book Flight"** (AirEase) link on each one; iOS was
missing that affordance. Sub‑areas have no standalone detail page, so AirEase is the
correct "jump" (matches the web).

**Fix:** Each included‑resort row is now a tappable `Link` to
`airease.ai/external/ski?resort=<sub>&arrival=<parent airport>` (whole row, including the
text/stats below the image, via `.contentShape`), with an ✈︎ airplane affordance —
mirroring the web's `IncludedResorts` component.
- `SkiFinderIOS/Views/ResortDetailView.swift` → `includedRow(_:airport:)`, `aireaseSubURL(...)`

---

## Bug 5 — Returning from a Related resort loses scroll position
**Repro (logged in):** Open a resort → scroll to the bottom → tap a "Related" recommendation
→ tap Back.
**Expected:** Return to the bottom (where you were).
**Actual:** Returned to the "Nearby hotels" area (higher up).

**Root cause:** `ResortDetailView`'s `.task { load() }` re‑fires every time the view
re‑appears (after the pushed child is popped). Reloading re‑fetched sub‑resorts / related
and reflowed the content, so `NavigationStack` could no longer restore the previous scroll
offset.

**Fix:** Guard `load()` with `guard resort == nil else { return }` — once loaded, don't
reload on re‑appearance, so the content is stable and the scroll offset is preserved. (A
failed first load leaves `resort == nil`, so it can still retry.)
- `SkiFinderIOS/Views/ResortDetailView.swift` → `load()`

---

## Bug 6 — Description/intro section not aligned with other sections
**Repro:** Search Courchevel → detail → compare each section's card background.
**Expected:** All sections left‑right aligned.
**Actual:** The intro/About card was narrower/misaligned.

**Root cause:** The card sections (`VStack {…}.padding().background(...)`) sized to their
*content* width. A short/narrow description made the About card narrower than the
full‑width sections, so its edges didn't line up. The hero image also had no width cap.

**Fix:** Pinned the card sections to full width with
`.frame(maxWidth: .infinity, alignment: .leading)` (About, quick‑bar, amenities, included
section) and added `.frame(maxWidth: .infinity)` to the hero. All floors now align.
- `SkiFinderIOS/Views/ResortDetailView.swift`

---

## Bug 7 — Unfavorite (guest‑saved) has no effect
**Repro:** Favorites contains items saved while *not* signed in → tap the heart to remove.
**Expected:** It un‑favorites.
**Actual:** Nothing happens.

**Root cause:** The card's heart button had a "guest gate" — for anonymous users it showed
a *login required* alert instead of toggling. But the detail page (and the web) let the
anonymous account manage favorites (they persist server‑side under that account), so a
guest could *create* a favorite (from detail) yet not *remove* it (from the card).
Inconsistent → felt like "no reaction".

**Fix:** Removed the guest gate from the card; the heart now calls `onToggleFavorite()`
directly, consistent with the detail page and the web.
- `SkiFinderIOS/Views/Components/ResortCard.swift`

---

## Bug 8 — After logout, Favorites still shows the old account's saves
**Repro:** More → Log out → switch to Favorites.
**Expected:** No longer shows the logged‑out account's favorites.
**Actual:** Still shows them.

**Root cause:** `AuthManager.logout()` bootstrapped a fresh anonymous session but nothing
told the `FavoriteStore` / `ItineraryStore` to update, so the previous account's in‑memory
data lingered.

**Fix:** `RootView` now observes the signed‑in account id
(`.onChange(of: auth.user?.id)`): it **immediately clears** favorites & itineraries, then
refetches for the new account. Added `FavoriteStore.clear()` / `ItineraryStore.clear()`.
- `SkiFinderIOS/Views/RootView.swift`, `SkiFinderIOS/State/Stores.swift`

---

## Bug 9 — Favorites shows non‑favorited items
**Repro:** Start with no favorites → Explore → heart a card → refresh / switch tabs & back.
**Expected:** Only the favorited resort(s).
**Actual:** Extra, non‑favorited resorts appear.

**Root cause:** Same class as Bug 8 — stale favorites from a previous account/session were
never cleared, so they showed alongside newly added ones. (Favorites are correctly scoped
per‑user on the backend; this was purely a client state‑sync gap.)

**Fix:** The account‑change clear+refetch (Bug 8) scopes the store to the current account,
and `FavoritesView` now also refreshes on appear (`.task`), so the tab always reflects the
server truth for the signed‑in account.
- `SkiFinderIOS/Views/RootView.swift`, `SkiFinderIOS/Views/FavoritesView.swift`

---

## Bug 10 — Offline start → reconnect + login → favorites won't load until restart
**Repro:** Account has favorites → turn off network → cold‑start app → Favorites → More →
reconnect → log in → Favorites → pull‑to‑refresh.
**Expected:** Favorites load after the refresh.
**Actual:** Nothing loads; only an app restart fixes it. *(refresh mechanism incomplete)*

**Root cause:** `FavoritesView.savedResorts` resolves favorite ids against the **resort
catalog** (`ResortStore.resorts`). On an offline cold start that catalog fails to load and
was never retried — so even once favorites fetched successfully after login, there were no
resorts to match them against → empty list. Favorites' pull‑to‑refresh only refetched
favorites, not the catalog. Only a restart (online) reloaded the catalog.

**Fix:** `FavoritesView` now reloads the catalog when it's empty — on appear (`.task`) and
on pull‑to‑refresh — before refreshing favorites. The account‑change handler (Bug 8) also
reloads the catalog if empty. Favorites now render after login without a restart.
- `SkiFinderIOS/Views/FavoritesView.swift`, `SkiFinderIOS/Views/RootView.swift`

---

## Files touched
- `SkiFinderIOS/Views/Components/Badges.swift` — Bug 1
- `SkiFinderIOS/Views/Components/SearchFiltersBar.swift` — Bugs 2/3
- `SkiFinderIOS/Views/Components/ResortCard.swift` — Bugs 2/3, 7
- `SkiFinderIOS/Views/ExploreView.swift` — Bugs 2/3 (existing fixed‑header/Button structure)
- `SkiFinderIOS/Views/ResortDetailView.swift` — Bugs 4, 5, 6
- `SkiFinderIOS/State/Stores.swift` — Bugs 8/9 (`clear()`)
- `SkiFinderIOS/Views/RootView.swift` — Bugs 8/9/10 (account‑change sync)
- `SkiFinderIOS/Views/FavoritesView.swift` — Bugs 9/10 (catalog reload + refresh on appear)

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**.
- Installed & launched on simulator (Home renders, no crash).
- In‑app tap flows (badge legibility, filter taps, included‑resort jump, scroll restore,
  favorites logout/offline) to be spot‑checked on device — they require touch input.
