# SkiFinderIOS — QA Bug Fixes: 3D Globe & Compare (2026‑07‑02)

Second batch — 9 QA‑reported bugs on the **3D Globe** page (`Explore3DView`), the resort
detail globe (`ResortGlobe`), and the **Compare** page. All are **local iOS changes**
(ship with the next Xcode archive; nothing deployed). Built with scheme `SkiFinderAI`
→ **BUILD SUCCEEDED**, installed & launched on the simulator.

| # | Bug | Status |
|---|-----|--------|
| 1 | Detail 3D globe doesn't show the resort until you zoom/reset | ✅ Fixed |
| 2 | Switching country doesn't move the 3D globe | ✅ Fixed |
| 3 | Searching a resort name doesn't auto‑locate the globe | ✅ Fixed |
| 4 | English mode shows Chinese map labels | ✅ Fixed |
| 5 | Keyboard won't dismiss when tapping the map / blank area | ✅ Fixed |
| 6 | English "All Countries" button overflows/overlaps the search bar | ✅ Fixed |
| 7 | After 2D→3D the resort disappears from the 3D globe again | ✅ Fixed (same fix as #1) |
| 8 | Airport search (e.g. RNO) fails | ✅ Fixed |
| 9 | 3D globe & Compare search missing the one‑tap clear button | ✅ Fixed |

---

## Bugs 1 & 7 — 3D globe doesn't frame the resort (detail page)
**Repro 1:** Airports on → open a resort → detail → 3D globe floor: default 3D view doesn't
show the resort; only after zoom (or restoring) does it appear (2D is fine).
**Repro 7:** After the zoom fixes it, switching to 2D and back to 3D loses it again.

**Root cause:** `ResortGlobe` (a `UIViewRepresentable`) set the pitched 3D `MKMapCamera`
inside `makeUIView` — *before* SwiftUI had given the map a size. A camera set on a
zero‑sized map view doesn't take, so the resort was off‑screen until a user gesture forced
a re‑layout. The `.id(is3D)` on the card recreates the view on a 2D→3D swap, hitting the
same makeUIView timing → same failure (bug 7).

**Fix:** Apply the initial camera **after layout**, once the map has a real size — driven
from `updateUIView` *and* `mapViewDidFinishLoadingMap`, guarded by a one‑shot flag on the
coordinator (which now holds the resort + is3D). Because a 2D→3D swap creates a fresh
coordinator, it re‑frames correctly every time.
- `SkiFinderIOS/Views/Components/ResortGlobe.swift` → `Coordinator.applyInitialCamera(_:)`,
  `updateUIView`, `mapViewDidFinishLoadingMap`

---

## Bug 2 — Switching country doesn't move the globe
**Repro:** 3D Globe → All countries → Canada.
**Expected:** Globe recenters on Canada.
**Actual:** Stays put.

**Root cause:** Changing `country` only filtered the markers; the camera was never moved.

**Fix:** `.onChange(of: country)` flies the camera to enclose that country's resorts (and
clears any stale selection).
- `SkiFinderIOS/Views/Explore3DView.swift` → `focusOnFiltered()`

---

## Bug 3 — Search doesn't auto‑locate the resort
**Repro:** Type a resort name → it matches.
**Expected:** Globe rotates/zooms to the match.
**Actual:** Stays at the previous position.

**Fix:** `.onChange(of: search)` flies to the filtered match(es) — a single match zooms in
on it, several frame their bounding box. No‑op when nothing matches (a mistyped query
leaves the view untouched).
- `SkiFinderIOS/Views/Explore3DView.swift` → `focusOnFiltered()`

---

## Bug 4 — English mode shows Chinese map labels
**Repro:** English mode → 3D Globe → map place labels are Chinese.

**Root cause:** The app's own strings are correctly localized, but MapKit renders its place
labels in the **device** language and has no per‑map language API. On a Chinese device with
the app toggled to English, the map showed Chinese.

**Fix:** Pin the system‑framework language to the in‑app language by setting
`AppleLanguages` (`en` / `zh‑Hant`) — applied at launch from the stored preference (before
any map is created) and whenever the language changes. The globe maps also carry
`.id(language.current)` so they're recreated to pick up the language.
- `SkiFinderIOS/State/LanguageManager.swift` → `applySystemLanguage(_:)`
- `SkiFinderIOS/Views/Explore3DView.swift`, `SkiFinderIOS/Views/Components/ResortGlobe.swift`

> Note: launching in a given language shows correct map labels immediately. A *mid‑session*
> language switch updates the UI at once; already‑cached map tiles fully refresh on the next
> launch (MapKit caches the label language per process).

---

## Bug 5 — Keyboard won't dismiss on tapping the map / blank
**Repro:** Paste long text & search → tap a blank area or the map → keyboard stays up.

**Fix:** Bound the search field to a `@FocusState`; a tap on the map (via
`.simultaneousGesture`, so map pan/zoom still work) or the empty‑state area dismisses it,
plus a **Done** button on the keyboard toolbar.
- `SkiFinderIOS/Views/Explore3DView.swift`

---

## Bug 6 — English "All Countries" overflows into the search bar
**Repro:** English mode → tap the search bar → the country button overflows upward and
overlaps the search field.

**Root cause:** All four controls (country, airports, 2D/3D, reset) were crammed into one
row; the longer English labels overflowed and mis‑laid‑out over the search field.

**Fix:** Split the controls across rows — **Country + 2D/3D** on one line, **Airports +
Reset** on the next — with `Spacer(minLength:)` and `.lineLimit(1)` so nothing overflows in
either language.
- `SkiFinderIOS/Views/Explore3DView.swift`

---

## Bug 8 — Airport search (RNO) fails
**Repro:** Airports on → search "RNO".
**Expected:** Matches (Reno).
**Actual:** No result.

**Root cause:** The globe search only matched resort name/location — not airport code or
name — so an airport code like `RNO` matched nothing.

**Fix:** The filter now also matches `airport_code`, `airport_name`, and `country`.
- `SkiFinderIOS/Views/Explore3DView.swift` → `filtered`

---

## Bug 9 — Missing one‑tap clear button (3D Globe & Compare)
**Repro:** Explore has a ✕ clear button in its search; 3D Globe and Compare don't.

**Fix:** Added the same clear (✕) button to both search fields (visible when non‑empty).
- `SkiFinderIOS/Views/Explore3DView.swift`, `SkiFinderIOS/Views/CompareResortsView.swift`

---

## Files touched
- `SkiFinderIOS/Views/Components/ResortGlobe.swift` — Bugs 1, 7 (+ #4 map recreation)
- `SkiFinderIOS/Views/Explore3DView.swift` — Bugs 2, 3, 4, 5, 6, 8, 9
- `SkiFinderIOS/Views/CompareResortsView.swift` — Bug 9
- `SkiFinderIOS/State/LanguageManager.swift` — Bug 4

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**; installed & launched
  (Home renders, no crash).
- The globe/compare flows are tap‑driven; the iOS Simulator renders the app as a Metal
  surface (its controls aren't exposed to host automation), so please spot‑check on device:
  country switch fly‑to, search auto‑locate, 3D framing on open & after 2D→3D, keyboard
  dismiss, English filter layout, RNO search, and the clear buttons.
