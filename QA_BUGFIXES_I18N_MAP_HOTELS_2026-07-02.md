# SkiFinderIOS — QA Bug Fixes: i18n / Map / Hotels (2026‑07‑02)

Fourth batch — 10 QA‑reported bugs. Several were already resolved by in‑flight
refactors; the rest are fixed here. All iOS changes are **local** (next Xcode archive).
**Bug 5 additionally needs a backend deploy** (image proxy) — code‑complete & smoke‑tested,
awaiting your approval to deploy. Built `SkiFinderAI` → **BUILD SUCCEEDED**, installed & launched.

| # | Bug | Status |
|---|-----|--------|
| 1 | Chinese mode: date months / status still English | ✅ Fixed |
| 2 | Nearby‑hotels rating/review count wraps to a 2nd line | ✅ Already fixed |
| 3 | Far‑future flight date → raw English server error | ✅ Already fixed |
| 4 | Max system font → detail page overlaps/overflows | ✅ Covered (font pinned) |
| 5 | All nearby‑hotel covers fail → placeholder | ✅ Fixed (backend — **needs deploy**) |
| 6 | Itinerary start/end date field names not shown | ✅ Already fixed |
| 7 | Resort stats (peak elevation etc.) not aligned | ✅ Already fixed |
| 8 | 3D map flattens to 2D when zoomed | ✅ Fixed |
| 9 | Credit says "Apple Maps" but map is AutoNavi (高德) | ✅ Fixed |
| 10 | Offline favorite tap does nothing | ⏭️ Not a bug (per your note) |

---

## Bug 1 — Chinese mode still shows English (dates, status)
**Repro:** Switch to 中文 → New Itinerary → date months show "Jun 28, 2026"; the trip
card's "planned" badge stays English.

**Fixes:**
- **Dates:** pinned the SwiftUI `\.locale` environment to the app language, so
  `DatePicker` renders months in Chinese ("6月") — `SkiFinderIOSApp.swift`.
- **Status:** the itinerary card now maps the raw status through
  `itinerary.status.<value>` (e.g. `planned` → 已規劃) — `ItineraryView.swift` +
  `Strings.swift` (both added by the in‑flight refactor).

> Not fixed (data limitation): resort/village **names** stay English — they're proper
> nouns and there's no translated‑name field in the catalog (only `description_zh`).

## Bug 2 — Nearby‑hotels count wraps
Already fixed: the rating + review‑count group carries `.fixedSize(horizontal:true)` so it
stays on one line — `NearbyHotels.swift` (`HotelRow`).

## Bug 3 — Far‑future flight date → unfriendly error
Already fixed: the flight date picker is constrained to a bookable window (today → ~11
months) via `dateRange`, so a 2050 date can't be entered — `FlightOptions.swift`.

## Bug 4 — Max system font overlaps
Covered: the app pins `\.dynamicTypeSize(.large)` at the root, so the max
accessibility font no longer enlarges/overlaps the layout — `SkiFinderIOSApp.swift`.

## Bug 6 — Itinerary date field names missing
Already fixed: each date is its own row — a visible label beside a `labelsHidden()`
picker — instead of two side‑by‑side labelled pickers (which squeezed the names into
unreadable vertical text) — `ItineraryView.swift`.

## Bug 7 — Resort stats not aligned
Already fixed: each stat cell fills its grid column with a shared min‑height and
`minimumScaleFactor`, so labels/values line up across both columns — `ResortStatsView.swift`.

## Bug 8 — 3D map flattens to 2D on zoom
**Repro:** Detail → Mountain Map → 3D → zoom → it looks flat (2D).

**Root cause:** MapKit drops the camera pitch toward 0 when you zoom out toward globe
scale (and after a double‑tap), which reads as flat.

**Fix (`ResortGlobe.swift`):**
- Constrain the 3D camera to a distance band (`setCameraZoomRange` 2.5–90 km) so you
  can't zoom out to the flat globe scale.
- If the pitch fully collapses in 3D mode (`< 12°`, e.g. after a double‑tap),
  `regionDidChangeAnimated` restores a 55° tilt.

> Best‑effort within MapKit's constraints (no public API to lock pitch); the perspective
> now persists through normal zoom.

## Bug 9 — Credit says "Apple Maps" but map is 高德 (AutoNavi)
**Root cause:** In the China region MapKit serves AutoNavi tiles, but the caption hard‑coded
"Apple Maps", contradicting what's on screen.

**Fix:** Neutralized the caption to not name a specific provider —
"Satellite & terrain imagery from the device map service." / "衛星與地形影像由裝置地圖服務提供。"
— `Strings.swift` (`map.cesiumCredit`).

## Bug 5 — All nearby‑hotel covers fail (placeholder) — needs deploy
**Root cause:** Hotel thumbnails are Google‑CDN URLs (`lh3.googleusercontent.com`, from
SerpAPI). Those hosts are **blocked in mainland China**, where QA is testing (confirmed by
bug 9's AutoNavi map), so every hotel cover failed while resort covers (served from
skifinder.ai) worked. From outside China the same URLs return HTTP 200.

**Fix (backend — `skifinder/backend/routers/hotels.py`):**
- New `GET /api/hotels/image?src=<url>` proxy: fetches an **allowlisted** thumbnail
  server‑side and streams it from our origin (reachable everywhere), with a 7‑day
  `Cache-Control`. Host allowlist (googleusercontent/gstatic/ggpht/serpapi) prevents an
  open relay (SSRF).
- The hotels API now rewrites each `image_url` to that same‑origin proxy path.
- iOS needs **no change** — `AsyncRemoteImage` already resolves the relative `/api/...`
  path against `skifinder.ai`. (The web client benefits too.)

**Smoke‑tested locally:** rewrite logic ✓, proxy fetches a real thumbnail (HTTP 200,
image/jpeg, 217 KB) ✓, SSRF guard rejects non‑allowlisted hosts (400) ✓.

> ⚠️ **Requires deploying the backend** to take effect. Not deployed — your call. Until then,
> hotel covers keep showing the graceful bed placeholder. (Optional follow‑up: a Cloudflare
> cache rule on `/api/hotels/image*` for edge caching.)

## Bug 10 — Offline favorite does nothing
Per your message, **not a bug** — skipped. (For reference, the favorite heart already
surfaces a network‑error alert on failure via `FavoriteHeartButton`.)

---

## Files touched
- `SkiFinderIOS/SkiFinderIOSApp.swift` — Bug 1 (locale env)
- `SkiFinderIOS/Views/Components/ResortGlobe.swift` — Bug 8 (zoom band + pitch restore)
- `SkiFinderIOS/Localization/Strings.swift` — Bug 9 (map credit)
- `skifinder/backend/routers/hotels.py` — Bug 5 (image proxy + rewrite) **[deploy needed]**
- Already fixed by in‑flight refactor: `NearbyHotels.swift` (2), `FlightOptions.swift` (3),
  `ItineraryView.swift` + `Strings.swift` (1 status, 6), `ResortStatsView.swift` (7)

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**; installed & launched.
- Backend proxy smoke‑tested against the live thumbnail URLs (see above).
- Tap‑driven flows (Simulator = Metal surface, not host‑automatable) to spot‑check on device:
  Chinese date months, 3D map staying pitched on zoom, the map caption, and — after a backend
  deploy — nearby‑hotel covers loading in‑region.
