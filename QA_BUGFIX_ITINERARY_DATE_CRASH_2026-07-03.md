# SkiFinderIOS — Crash Fix: Itinerary Date Picker (2026‑07‑03)

**Severity: high (crash).** Local iOS change; built `SkiFinderAI` → **BUILD SUCCEEDED**, installed & launched.

## Bug
Plan Itinerary → set **start date to Jan 1, 4001** → tap the **end date** → app crashes.

## Root cause
Both itinerary date pickers used **unbounded** ranges:
- start: `in: Date()...`  (no upper bound → year 4001 selectable)
- end: `in: startDate...` (no upper bound)

With `startDate` in the far future, opening the end picker builds a `ClosedRange<Date>`
spanning an enormous interval; that (and an out‑of‑order `start...end`) trips a
`ClosedRange` precondition / date math overflow and crashes.

## Fix
Bounded, always‑valid ranges of **today … today + 10 years**, applied to every itinerary
date picker, plus clamping so a bad value can never reach a picker:

- `startRange = minDate...maxDate` (min = start of today, max = +10 years).
- `endRange = clamp(startDate, minDate, maxDate)...maxDate` — the lower bound is clamped
  into `[minDate, maxDate]`, so `lowerBound <= upperBound` **always** holds (the crash was a
  `lowerBound > upperBound` range).
- `.onChange(of: startDate)` keeps `end` within `[start, maxDate]` (no end‑before‑start,
  no past dates, no beyond‑10‑years).
- On **edit**, loaded `start_date`/`end_date` are clamped into the window, so an existing
  out‑of‑range record (e.g. a previously‑saved 4001 date) can't crash the pickers either.
- `submit()` still clamps `end = max(end, start)` on save (belt‑and‑suspenders).

Applied to both screens that plan trips:
- `SkiFinderIOS/Views/ItineraryView.swift` (Plan Itinerary form)
- `SkiFinderIOS/Views/ItinerarySuggestionsView.swift` (AI suggester — also gained the
  missing end‑≥‑start guard)

`FlightOptions.swift` was already bounded (today → ~11 months), so no change there.

## Logical rules now enforced (per request)
- ❌ Past dates — pickers start at **today**.
- ❌ More than **10 years** ahead — pickers end at **today + 10y**.
- ❌ End before start — `onChange` + `submit()` clamp keep `end ≥ start`.
- ❌ Absurd dates (4001) — no longer selectable.

## Verification
- `xcodebuild -scheme SkiFinderAI … build` → **BUILD SUCCEEDED**; installed & launched.
- Range math is crash‑safe by construction (lower bound always ≤ upper bound).
- Please spot‑check on device: new itinerary can't scroll past +10y or before today;
  moving start forward pulls end along; editing an old record opens without crashing.
