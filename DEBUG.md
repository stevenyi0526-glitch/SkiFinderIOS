# SkiFinderIOS — QA Bug Tracker (DEBUG.md)

Consolidated status of QA-reported bugs. Newest batch first. All fixes are **local iOS
changes** (ship with the next Xcode archive) unless marked otherwise.
Older batches have their own detail docs, linked at the bottom.

**Legend:** ✅ Fixed (built & verified compiling) · 🔶 Fixed, needs device spot-check · ⏳ Pending · 🚫 Not a bug / won't fix

---

## Batch 12 — "View All → Zermatt", second mechanism closed (2026-07-12) — build: BUILD SUCCEEDED, installed & launched

Beyond the Batch-11 sticky item-destination (which made the Explore tab permanently re-show a
previously viewed resort — the primary cause of this report), a second, legitimate mechanism
produces the identical symptom: **tabs resume their old navigation stack**. If a resort detail
was left open on the Explore tab, "View All" switched to that tab and iOS showed the detail on
top with the Explore list behind it.

**Fix:** `TabRouter.open(_:)` — explicit cross-tab jumps now switch the tab AND pop that tab's
stack to its root (each `NavStack` observes a reset epoch scoped to its tab). Applied to Home's
"View All" (→ Explore root) and the 3D-globe banner (→ 3D Globe root). Normal tab-bar taps keep
the standard resume behavior. `RootView.swift`, `HomeView.swift`.

**Also (user decision):** removed the 3D mountain map's 2,500 m zoom-in floor — zooming in is
now unrestricted (the 90 km zoom-out cap stays, since MapKit flattens pitch toward globe
scale). Trade-off accepted: at very close range the terrain relief exceeds the elevation
mesh's resolution and the view reads flatter; the pitch-restore keeps the camera tilted.
`ResortGlobe.swift`.

---

## Batch 11 — NAVIGATION REGRESSION found & fixed (2026-07-12) — build: BUILD SUCCEEDED, installed & launched

**User-reported repro on the LATEST build:** Zermatt → tap related Verbier → lands on a
ghost **Zermatt** pushed on top of Verbier (back button shows "Verbier"). Confirmed real —
this partially invalidates Batch 10's "stale build" conclusion.

**Root cause (regression introduced in Batch 5):** two incompatible navigation mechanisms
were mixed. Batch 5 made each tab's `NavigationStack` **path-bound** (for the login
pop-to-root), while Home/Explore still pushed resort details via
`.navigationDestination(item:)` — which is **not represented in a bound path**. Sequence:
resort opened via the item mechanism (path stays empty) → any later value/path push (e.g.
a related-resort link) makes SwiftUI rebuild the stack as *root → path screens → still-active
item screen on top* → ghost re-push of the first resort. This one defect can also manifest
as: "View All / CTA buttons open Zermatt", "search bar navigates to a resort", and broken
back behavior — i.e. several of the retested reports were REAL on current builds.

**Fix — one mechanism only:** new per-tab `NavRouter` (`@Published path`); ALL programmatic
pushes now go through `nav.push(route)` appending to the same bound path that
`navigationDestination(for: AppRoute.self)` serves. Removed both
`.navigationDestination(item:)` usages and the stale `pushedResortId` state; converted the
remaining NavigationLink-form resort cards (Favorites, Detail-related) to router pushes; and
**deleted ResortCard's NavigationLink fallback entirely** (onTap is now required), so the
in-ScrollView tap-steal class can't be reintroduced. Login pop-to-root still works via
`router.path` reset on `authEpoch`.

Files: `RootView.swift` (NavRouter), `HomeView.swift`, `ExploreView.swift`,
`FavoritesView.swift`, `ResortDetailView.swift`, `ResortCard.swift`.

**Re-evaluation of the retested reports in light of this:**
- Ghost-navigation class (View-All→Zermatt, related→ghost push, search-bar→resort, wrong
  back landing): root-caused here; fixed by unification (+ the Batch-10 image hit-test fix,
  which was a second, independent contributor).
- Scroll-restore-to-bottom: the ghost stack corrupted back behavior; with navigation unified
  and heights stabilized (Batches 9–10), retest should pass.
- Compare-X, prefs blank lines, 3D zoom flatten: independent of navigation; verified/hardened
  in Batch 10 (3D flatten remains partly an Apple terrain-data limitation).

---

## Batch 10 — QA retest sweep, adversarially verified (2026-07-12) — build: BUILD SUCCEEDED, installed & launched

All 6 reports were retests of earlier fixes. Ran a 6-agent adversarial verification of the
current source: **5 of 6 fixes confirmed solid; 1 (View All → Zermatt) was confirmed STILL
reproducible** via a subtle hit-testing hole — now closed two ways. Several defense-in-depth
hardenings from the verification were also applied.

**Build-version finding:** the QA reports match archive **v1.01 (build 1), created Jul 03
01:31** — which predates the Jul-05 fix batches entirely. Archives v1.01(2)/v1.02 (Jul 06)
and v1.03 (Jul 09) contain all fixes. → **QA must test v1.03 or later.**

| # | Bug (retest) | Verdict on current source | Action |
|---|--------------|---------------------------|--------|
| 1 | 精選「查看全部」開啟 Zermatt | **Still reproducible — real hole found.** SwiftUI `.clipped()` clips drawing but NOT hit-testing: a scaled-to-fill cover photo taller than the card's 200-pt frame extended the card button's tap area ~30 pt above the visible card, across the 12-pt gap, onto "View All" (intermittent, photo-aspect-dependent). | Fixed at **both** levels: cover images are now `.allowsHitTesting(false)` + frame-confined `contentShape` in `AsyncRemoteImage.swift` (protects every screen), and `ResortCard` confines its tap target to the visible rounded card. |
| 2 | 2D→3D 後度假村消失 | Fixed (batch 9 `FramingMapView` verified; camera zoom band doesn't clamp the initial camera; recreation via `.id` confirmed). | Hardened: layout hook detaches after framing; guard comment on the required `.id` modifier. |
| 3 | 對比第一個無法刪除 | Fixed (batch 6 toggle verified — it also eliminated the duplicate-ForEach-identity failure mode; X hit area verified). | Hardened: X enlarged to the 44-pt HIG minimum; resort catalog deduped by id in `ResortStore`. |
| 4 | 偏好 11 行後異常空白 | Sanitizer verified present, but the underlying artifact is a SwiftUI defect: a **ranged** `lineLimit(3...6)` on a vertical TextField in a Form mis-measures once content exceeds the bound (hard lines OR soft wrap). | Real fix applied: fixed-height row via `lineLimit(6, reservesSpace: true)` — constant height can't mis-measure; overflow scrolls in place. Sanitizer kept as input hygiene (500 chars, blank-line collapse, 10-line cap). |
| 5 | 3D 放大變平面 | Fixed code-wise (2500 m zoom floor enforced by MapKit for gestures; pitch-restore verified). Residual is a **platform/data limit**: regions where Apple ships no 3D terrain (e.g. South Korea) drape flat at close zoom regardless — not code-fixable, no API to detect. | Hardened: pitch-restore now state-driven (no 0.5 s timer window that could strand the map flat; no animation loop when MapKit clamps pitch). |
| 6 | 返回後停在附近飯店 | Fixed (batch 9 guards verified; all detail children accounted for — image caches hit synchronously, fixed frames throughout). | Hardened residual height-instability: hotel/weather loads that get cancelled by navigation now retry cleanly instead of pinning error states; flight re-search keeps old results on screen instead of collapsing the card. |

### Files touched (hardenings)
`AsyncRemoteImage.swift`, `ResortCard.swift`, `ResortGlobe.swift`, `CompareResortsView.swift`,
`Stores.swift`, `ItinerarySuggestionsView.swift`, `NearbyHotels.swift`, `WeatherCard.swift`,
`FlightOptions.swift`

---

## Batch 9 — regressions re-rooted (2026-07-05) — build: BUILD SUCCEEDED, installed & launched

Two retests of earlier fixes failed; both had a second, deeper root cause now fixed.

| # | Bug | Status | Fix |
|---|-----|--------|-----|
| 1 | 查看相關推薦返回後停在「附近飯店」而非原位置 | 🔶 | Real cause: on pop-back `.task` re-fires and **WeatherCard + NearbyHotels reloaded unconditionally** — the hotel list collapsed to a spinner, the page shrank, and the restored pixel offset landed in the hotels area. Both now load **once** (weather's manual refresh still works), so content height is stable and NavigationStack restores the true position. `WeatherCard.swift`, `NearbyHotels.swift` |
| 2 | 2D→3D 切換後 3D 視圖中度假村又消失 | 🔶 | Real cause: on the recreated map the tiles are **already cached**, so `mapViewDidFinishLoadingMap` never fires, and `updateUIView` runs before layout — no hook ever applied the initial camera. New `FramingMapView` subclass applies the camera from `layoutSubviews` (guaranteed to run once the view has real bounds, cached tiles or not). `ResortGlobe.swift` |

---

## Batch 8 — login / itinerary polish (2026-07-05) — build: BUILD SUCCEEDED, installed & launched

| # | Bug | Status | Fix |
|---|-----|--------|-----|
| 1 | 登入頁沒有忘記密碼選項 | ✅ | Added 忘記密碼？ under the password field. There is no self-service reset endpoint, so it opens the same channel as skifinder.ai/support: an explanation alert with a one-tap email to steven.yi@airease.ai (prefilled subject). `AuthViews.swift`, `Strings.swift` |
| 2 | 行程名稱首尾空格未過濾 | ✅ | Title (and description) are trimmed before saving; the duplicate-name check already compared trimmed values. `ItineraryView.swift` |

---

## Batch 7 — itinerary / auth / compare (2026-07-05) — build: BUILD SUCCEEDED, installed & launched

| # | Bug | Status | Fix |
|---|-----|--------|-----|
| 1 | 取得建議後鍵盤未收起 | ✅ | Fields bound to a `@FocusState`; `generate()` clears it so the keyboard drops when the search starts. `ItinerarySuggestionsView.swift` |
| 2 | 備註貼上 2 次文本後界面異常擴展 | ✅ | Same sanitizer as the AI 偏好 field applied to the itinerary 說明/備註 field — 500-char cap + blank-line collapse on type/paste. `ItineraryView.swift` |
| 3 | 新建同名行程無錯誤提示 | ✅ | Client-side duplicate check (case-insensitive, trimmed) on create/update → 已存在同名行程 error; editing keeps its own name. `ItineraryView.swift` |
| 4 | AI 推薦 → 詳情底部「相關度假村」空白 | ✅ | The related list often contains only the resort itself; after filtering, an empty result now shows 暫無相關度假村 instead of a header over blank space. `ResortDetailView.swift` |
| 5 | 對比勾選後無法取消 | ✅ already fixed (batch 6) | Adder rows toggle — verified present; QA tested a pre-fix build. |
| 6 | 人數自動填 2 且無欄位標題 | ✅ | Converted to a labeled row (人數 label + right-aligned value field) so the meaning shows even when pre-filled. `ItinerarySuggestionsView.swift` |
| 7 | 已加入的度假村按鈕仍高亮但點擊無反應 | ✅ | Chips now show a checked/tinted "added" state and **toggle** — tapping an added resort removes it. `ItineraryView.swift` |
| 8 | 純空格密碼可註冊 | ✅ | Registration rejects any whitespace in the password (密碼不可包含空白字元) before the ≥6 length check. `AuthViews.swift` |
| 9 | 登入按鈕 1 字元密碼即可點擊 | ✅ | Login button now gates at ≥6 characters, matching registration. `AuthViews.swift` |
| 10 | 編輯中的行程仍顯示在列表 | ✅ | The itinerary open in the edit form is hidden from the list below (the form itself represents it). `ItineraryView.swift` |

---

## Batch 6 — More tab #2 (2026-07-05) — build: BUILD SUCCEEDED, installed & launched

| # | Bug | Status | Fix |
|---|-----|--------|-----|
| 1 | 切換中文後 More 未翻譯 | ✅ | Tab label, page title, and both section headers ("Account", "Language / 語言") were hardcoded — now localized via `nav.more` (更多), `more.account` (帳戶), `more.language`. `MoreView.swift`, `RootView.swift`, `Strings.swift` |
| 2 | 新增行程未儲存離開頁面無提示 | 🔶 | When the form has unsaved content, the back button is replaced by one that asks **儲存並離開 / 放棄變更 / 取消** ("Save & Leave" offered only when the form is valid). `ItineraryView.swift` |
| 3 | 雙擊建立 → 行程重複創建兩個 | ✅ | `submit()` has an in-flight guard (`saving`); the button disables and shows a spinner while the request runs. `ItineraryView.swift` |
| 4 | 中文模式地區下拉仍英文 | ✅ already fixed (batch 5) | Verified `language.term()` in `SearchFiltersBar` — QA tested a pre-fix build. |
| 5 | 比較兩個度假村內容未對齊 | ✅ | Card titles reserve two lines (`lineLimit(2, reservesSpace: true)`) so a wrapping name no longer shifts one card's rows out of line with its neighbor's. `CompareResortsView.swift` |
| 6 | 人數欄可貼上非數字 | ✅ already fixed (batch 5) | `onChange` digit-filter also runs on paste; non-digits are stripped, and `generate()` clamps ≥1. |
| 7 | 偏好欄多行後出現異常空白行 | 🔶 | Input capped at 500 chars and runs of 3+ newlines collapsed to one blank line while typing/pasting. `ItinerarySuggestionsView.swift` |
| 8 | 取得建議後切換語言，建議區塊語言未切換 | ✅ | AI-generated content can't be re-labelled statically — on language switch, suggestions (and AI 推薦 reasons/summary) **auto-regenerate** in the new language, with the loading state shown. `ItinerarySuggestionsView.swift`, `AiRecommendationsView.swift` |
| 9 | 意見反饋錯誤 email 仍可提交 | ✅ | Email optional, but when provided it's validated client-side (trim + regex) with the localized 請輸入有效的電子郵件地址 message. `FeedbackView.swift` |
| 10 | 註冊/登入 email 帶表情符號仍成功 | ✅ already fixed (batch 5) | The full-string regex rejects emoji in any position (character classes only allow ASCII email characters). |

---

## Batch 5 — "More" tab (2026-07-05) — build: BUILD SUCCEEDED, installed & launched

| # | Bug | Status | Fix |
|---|-----|--------|-----|
| 1 | 行程開始日期設為 4001 年後點結束日期 → 閃退 | ✅ (fixed 07-03, verified present) | Both itinerary screens use bounded pickers **today…+10 年**; end range's lower bound clamped so `lower ≤ upper` always holds; loaded dates clamped on edit. `ItineraryView.swift`, `ItinerarySuggestionsView.swift` |
| 2 | 比較清單第一個度假村新增後無法取消 | 🔶 | Adder rows now **toggle** (tap again to deselect); compare-card ✕ got a larger explicit hit area (`padding(6)` + `contentShape`) + `.plain` style. `CompareResortsView.swift` |
| 3 | 中文模式下「地區」下拉值仍為英文 | ✅ | Region (continent) options now display via the term-translation map (北美洲/亞洲/歐洲/大洋洲/南美洲); 3D globe country picker translated too (加拿大, 日本, 瑞士 …). `SearchFiltersBar.swift`, `Explore3DView.swift`, `Strings.swift` |
| 4 | 編輯中刪除該行程：表單未關閉，更新靜默失敗 | ✅ | Deleting the itinerary that's open in the form now **closes/reset the form**; update/create errors are no longer silent (see #9). `ItineraryView.swift` |
| 5 | 登入成功後跳回上一次的註冊頁 | 🔶 | New `authEpoch` bumped only on successful login/registration; each tab's `NavigationStack` observes it and **pops to root**, so Login→Register→Login chains land on the tab home. Favorite login sheet also auto-closes. `AuthManager.swift`, `RootView.swift`, `ResortCard.swift` |
| 6 | 度假村天數總和可超過整個行程天數 | ✅ | Steppers capped to the **unallocated trip days**; adding a resort blocked when no days remain; red warning + disabled save if dates shrink below the allocation. `ItineraryView.swift` |
| 7 | AI 行程人數可設為 0 | ✅ | Party-size field digits-only, max 2 chars, lone "0" auto-resets to **1**; `generate()` clamps to ≥1 and writes the value back. `ItinerarySuggestionsView.swift` |
| 8 | 註冊 email 帶空格 → 原始 HTTP 422 | ✅ | Client-side email validation (trim + regex) with localized message `auth.invalidEmail` on both Login & Register; trimmed values sent to the API. `AuthViews.swift`, `Strings.swift` |
| 9 | 行程名稱貼上長文本 → 建立失敗且無提示 | ✅ | Title capped at **120 chars** while typing (backend 422 limit); create/update now **throwing** and failures show an inline localized error instead of closing the form as if saved. `ItineraryView.swift`, `Stores.swift` |
| 10 | 取得建議後點擊建議地點無反應 | ✅ | Suggestion rows are now **NavigationLinks** to the matching resort's detail page (case-insensitive name match against the catalog; unmatched names stay plain rows). `ItinerarySuggestionsView.swift` |

### Carry-overs closed in this build (from batch 4)
- 中文模式日期顯示英文月份 → app-wide `.environment(\.locale, zh_Hant_TW / en_US)` pins DatePicker & calendar formatting to the in-app language. `SkiFinderIOSApp.swift`
- 行程卡右上角 "planned" 未翻譯 → `itinerary.status.planned/booked/completed` strings (已規劃/已預訂/已完成) via `statusLabel()`.
- 山地地圖版權字樣寫死 Apple Maps（中國區顯示高德） → neutral wording "衛星與地形影像由裝置地圖服務提供。"
- 3D 地圖縮放後變 2D → camera zoom band (2,500 m – 90,000 m) keeps the pitched 3D view in the range where terrain renders. `ResortGlobe.swift`

---

## Batch 4 — detail page / hotels / flights (2026-07-03 … 07-05)

| Bug | Status | Notes |
|-----|--------|-------|
| 新建行程部分內容顯示英文（月份/狀態/planned） | ✅ | Locale env + status strings (closed above) |
| 鄰近飯店推薦數換行 | ✅ | Rating/reviews/price/distance chips `fixedSize` (one line) |
| 航班日期過遠 → 不友好英文報錯 | ✅ | Flight date picker bounded to today…+331 天 (airline booking window) |
| 系統最大字體 → 詳情頁重疊溢出 | ✅ | App pinned to `.dynamicTypeSize(.large)` |
| 飯店封面全部佔位圖 | 🔶 backend deploy pending | SerpAPI/Google photo URLs are ephemeral AND Google is blocked in mainland China. iOS shows a bed-icon placeholder fallback now; the permanent fix (backend image proxy serving photos from skifinder.ai) is code-complete but **not yet deployed** — say the word and I'll deploy |
| 建立行程日期欄位名稱未顯示 | ✅ | Each date row shows its label beside a hidden-label picker |
| 山頂海拔等統計未對齊 | ✅ | Stats grid cells share equal height/alignment |
| 3D 放大變 2D | ✅ | Zoom band (closed above) |
| 版權顯示 Apple Maps 但地圖為高德 | ✅ | Neutral credit wording (closed above) |
| 斷網收藏無反應 | 🚫 per user | Declared not-a-bug; offline favorite taps do show a network-error alert since the FavoriteHeartButton refactor |

## Batch 3 — Home / AI / itinerary / flights / i18n (2026-07-02)
All 10 ✅ — details in `QA_BUGFIXES_HOME_FLIGHTS_2026-07-02.md`
(AI 推薦無反應、行程結束日期、精選 View All、收藏登入導向、過去日期、中文城市名自動配對機場代碼、Explore 搜尋框誤導航、繁中描述 description_zh …)

## Batch 2 — 3D globe & compare (2026-07-02)
All 9 ✅ — details in `QA_BUGFIXES_3D_GLOBE_2026-07-02.md`
(3D 初始不顯示度假村、國家切換/搜尋自動定位、英文模式中文地圖標籤、鍵盤收起、按鈕溢出、RNO 機場搜尋、清除按鈕 …)

## Batch 1 — Explore & list UI (2026-07-01)
All ✅ (價位標籤透明、篩選按鈕點擊範圍、搜尋框誤導航、included resorts 跳轉、返回位置、簡介對齊、收藏一致性 …)

## Related standalone docs
- `QA_BUGFIX_ITINERARY_DATE_CRASH_2026-07-03.md` — the 4001-date crash deep-dive
- `QA_BUGFIXES_HOME_FLIGHTS_2026-07-02.md` — batch 3 details
- `QA_BUGFIXES_3D_GLOBE_2026-07-02.md` — batch 2 details

---

### Known limitations / notes for QA
- **MapKit label language**: switching language mid-session refreshes UI text at once; already-cached map tiles refresh their label language on next app launch (no per-map language API).
- **3D terrain coverage**: Apple provides realistic 3D terrain only in supported regions; where unavailable (e.g. parts of China), the hybrid view renders satellite imagery without extrusion regardless of zoom.
- **Hotel photos in mainland China**: blocked until the backend image proxy is deployed (photos currently link to Google's CDN, which is unreachable there).
