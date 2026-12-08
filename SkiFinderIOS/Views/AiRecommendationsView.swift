import SwiftUI

struct AiRecommendationsView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore
    @EnvironmentObject var favorites: FavoriteStore

    @State private var skill = "intermediate"
    @State private var budget = "moderate"
    @State private var priority = "variety"
    @State private var group = "couple"
    @State private var terrain: Set<String> = []

    @State private var loading = false
    @State private var summary: String = ""
    @State private var results: [Recommendation] = []
    @State private var error: String?

    struct Recommendation: Identifiable {
        let id: String
        let resort: Resort
        let matchScore: Int
        let reason: String
    }

    var body: some View {
        Form {
            Section(language.t("ai.panelTitle")) {
                Picker(language.t("ai.skillLabel"), selection: $skill) {
                    Text(language.t("search.beginner")).tag("beginner")
                    Text(language.t("search.intermediate")).tag("intermediate")
                    Text(language.t("search.advanced")).tag("advanced")
                    Text(language.t("search.expert")).tag("expert")
                }
                Picker(language.t("ai.budgetLabel"), selection: $budget) {
                    Text(language.t("ai.budgetFriendly")).tag("budget")
                    Text(language.t("search.moderate")).tag("moderate")
                    Text(language.t("search.premium")).tag("premium")
                    Text(language.t("ai.luxuryNoLimit")).tag("luxury")
                }
                Picker(language.t("ai.groupLabel"), selection: $group) {
                    Text(language.t("ai.groupSolo")).tag("solo")
                    Text(language.t("ai.groupCouple")).tag("couple")
                    Text(language.t("ai.groupFamily")).tag("family")
                    Text(language.t("ai.groupFriends")).tag("friends")
                }
                Picker(language.t("ai.priorityLabel"), selection: $priority) {
                    Text(language.t("ai.priorityVariety")).tag("variety")
                    Text(language.t("ai.prioritySnow")).tag("snow")
                    Text(language.t("ai.priorityAmenities")).tag("amenities")
                    Text(language.t("ai.priorityScenery")).tag("scenery")
                    Text(language.t("ai.priorityNightlife")).tag("nightlife")
                }
                terrainToggle("powder", language.t("ai.terrainPowder"))
                terrainToggle("groomed", language.t("ai.terrainGroomed"))
                terrainToggle("park", language.t("ai.terrainPark"))
                terrainToggle("backcountry", language.t("ai.terrainBackcountry"))
                Button {
                    Task { await fetchRecommendations() }
                } label: {
                    HStack {
                        if loading { ProgressView().padding(.trailing, 4) }
                        Label(loading ? language.t("ai.analyzing") : language.t("ai.getBtn"), systemImage: "sparkles")
                    }
                }
                .disabled(loading || resortStore.resorts.isEmpty)
            }

            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline).foregroundStyle(.red)
                }
            }

            if !summary.isEmpty {
                Section(language.t("ai.summaryTitle")) {
                    Text(summary)
                }
            }

            if !results.isEmpty {
                Section {
                    ForEach(results) { rec in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(rec.resort.name).font(.headline)
                                Spacer()
                                Text("\(rec.matchScore)% \(language.t("ai.matchSuffix"))")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Color.purple.opacity(0.15), in: Capsule())
                                    .foregroundStyle(.purple)
                            }
                            Text("\(rec.resort.location), \(rec.resort.country)").font(.caption).foregroundStyle(.secondary)
                            Text(rec.reason).font(.subheadline)
                            NavigationLink(value: AppRoute.resortDetail(id: rec.resort.id)) {
                                Text(language.t("ai.viewDetails")).font(.caption.bold())
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Color.accentColor, in: Capsule()).foregroundStyle(.white)
                            }
                        }
                    }
                }
            } else if !loading {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "mountain.2").font(.largeTitle).foregroundStyle(.purple)
                        Text(language.t("ai.emptyTitle")).font(.headline)
                        Text(language.t("ai.emptyDesc")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity).padding(.vertical, 20)
                }
            }
        }
        .navigationTitle(language.t("ai.title"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        .task {
            // The "Get recommendations" button is disabled until the resort
            // catalog is available; make sure it loads (e.g. after an offline start).
            if resortStore.resorts.isEmpty { await resortStore.loadAll() }
        }
        // Recommendation reasons/summary are AI-generated in the previous
        // language — regenerate them when the app language changes.
        .onChange(of: language.current) { _, _ in
            if !results.isEmpty || !summary.isEmpty, !loading {
                Task { await fetchRecommendations() }
            }
        }
    }

    private func terrainToggle(_ key: String, _ label: String) -> some View {
        Toggle(label, isOn: Binding(
            get: { terrain.contains(key) },
            set: { v in if v { terrain.insert(key) } else { terrain.remove(key) } }
        ))
    }

    private func fetchRecommendations() async {
        loading = true; error = nil; defer { loading = false }
        guard !resortStore.resorts.isEmpty else {
            error = language.t("ai.error"); return
        }
        let langInstruction = language.current == .zhTW
            ? "IMPORTANT: Write the reason field for each recommendation and the summary field in Traditional Chinese (繁體中文)."
            : "Write all text fields in English."
        let resortData: [[String: Any]] = resortStore.resorts.map { r in
            [
                "id": r.id, "name": r.name, "location": r.location, "country": r.country,
                "rating": r.rating, "price_range": r.price_range, "total_runs": r.total_runs,
                "beginner_runs": r.beginner_runs, "intermediate_runs": r.intermediate_runs,
                "advanced_runs": r.advanced_runs, "annual_snowfall": r.annual_snowfall,
                "best_for": r.bestForList, "amenities": r.amenitiesList,
            ]
        }
        let resortJSON = (try? String(data: JSONSerialization.data(withJSONObject: resortData, options: []), encoding: .utf8)) ?? "[]"
        let terrainStr = terrain.isEmpty ? "No specific preference" : terrain.joined(separator: ", ")
        let prompt = """
You are a ski resort recommendation expert. Based on the user's preferences, recommend the top 3 best ski resorts.

\(langInstruction)

User Preferences:
- Skill Level: \(skill)
- Budget: \(budget)
- Priority: \(priority)
- Group Type: \(group)
- Terrain Preferences: \(terrainStr)

Available Resorts:
\(resortJSON)

Return JSON only. match_score must be integer 0-100.
"""
        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "recommendations": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "resort_id": ["type": "string"],
                            "match_score": ["type": "number"],
                            "reason": ["type": "string"],
                        ]
                    ]
                ],
                "summary": ["type": "string"],
            ]
        ]
        do {
            let resp = try await API.LLM.invoke(prompt: prompt, schema: schema)
            let recs = resp["recommendations"]?.arrayValue ?? []
            self.summary = resp["summary"]?.stringValue ?? ""
            self.results = recs.compactMap { v -> Recommendation? in
                guard let o = v.objectValue, let id = o["resort_id"]?.stringValue,
                      let resort = resortStore.resort(id: id) else { return nil }
                var raw = o["match_score"]?.doubleValue ?? 0
                if raw <= 1 { raw *= 100 }
                let reason = o["reason"]?.stringValue ?? ""
                return Recommendation(id: id, resort: resort, matchScore: Int(raw.rounded()), reason: reason)
            }
        } catch {
            print("ai rec: \(error)")
        }
    }
}
