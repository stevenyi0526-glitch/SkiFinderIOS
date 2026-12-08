# SkiFinder iOS

Native SwiftUI port of the SkiFinder web app. **All data is served by the same
FastAPI backend used by the web client** (the `backend/` folder in the repo).
The iOS app does not embed or duplicate any business logic — it simply calls
the existing REST endpoints under `/api/*`.

## Requirements

- Xcode 16 (uses synchronized-folder Xcode project format)
- iOS 17 deployment target
- The FastAPI backend running and reachable from the simulator/device

## Run the backend

From the repo root:

```bash
cd backend
pip install -r requirements.txt
uvicorn backend.main:app --reload --port 3333
```

By default the iOS app expects the backend at `http://localhost:3333`. The
bundled `Info.plist` already allows arbitrary HTTP loads (development only).

## Open the project

```bash
open SkiFinderIOS/SkiFinderIOS.xcodeproj
```

Select the `SkiFinderIOS` scheme, pick an iPhone 15 simulator, and Run.

## Pointing the app at a different backend

The base URL is read from the Info.plist key `SkiFinderAPIBaseURL`. To switch
to a deployed backend without rebuilding from source you can either:

1. Edit `SkiFinderIOS/Info.plist` and replace the value (e.g.
   `https://api.skifinder.example.com`).
2. Or override per-build by editing the value in the target's *Build Settings →
   Info.plist Values* (Xcode 16).
3. Or programmatically assign `APIConfig.baseURL = "..."` very early in
   `SkiFinderIOSApp.init`.

When pointing at a production host over HTTPS you should also tighten App
Transport Security in `Info.plist` (remove `NSAllowsArbitraryLoads`).

## Architecture

| Concern        | Implementation                                            |
| -------------- | --------------------------------------------------------- |
| HTTP           | `actor APIClient` + typed `enum API.*` endpoint namespaces |
| Auth           | `@MainActor AuthManager` — anonymous bootstrap, JWT in `UserDefaults`, automatic 401 retry |
| State          | `ResortStore`, `FavoriteStore`, `ItineraryStore` (`ObservableObject`) |
| Routing        | `TabView` + per-tab `NavigationStack` + `enum AppRoute` |
| Localization   | `LanguageManager` + `Strings.swift` (English & 繁體中文) |
| LLM            | `API.LLM.invoke(prompt:schema:)` → backend `/api/llm/invoke` |
| Weather        | `API.Weather.get(resortId:)` → backend `/api/weather/{id}` |
| Globe          | `Explore3DView` uses MapKit's hybrid+realistic globe (iOS equivalent of the web's CesiumJS view) |

## Parity with the web app

Every page in `src/pages/` has a corresponding SwiftUI screen:

| Web page               | iOS view                       |
| ---------------------- | ------------------------------ |
| `Home.jsx`             | `HomeView`                      |
| `Explore.jsx`          | `ExploreView`                   |
| `Explore3D.jsx`        | `Explore3DView` (MapKit globe)  |
| `ResortDetail.jsx`     | `ResortDetailView`              |
| `Favorites.jsx`        | `FavoritesView`                 |
| `CompareResorts.jsx`   | `CompareResortsView`            |
| `Itinerary.jsx`        | `ItineraryView`                 |
| `ItinerarySuggestions.jsx` | `ItinerarySuggestionsView`  |
| `AiRecommendations.jsx`| `AiRecommendationsView`         |
| `Feedback.jsx`         | `FeedbackView`                  |
| `Login.jsx`            | `LoginView`                     |
| `Register.jsx`         | `RegisterView`                  |

All filter rules (continent grouping, J-Pow resort set, beginner/advanced
thresholds) and LLM prompt templates mirror the web implementations.
