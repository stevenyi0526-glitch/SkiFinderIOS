import SwiftUI

struct ItinerarySuggestionsView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore

    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 5, to: Date()) ?? Date()
    @State private var skill = "intermediate"
    @State private var budget = "moderate"
    @State private var partySize = "2"
    @State private var prefs = ""

    @State private var loading = false
    @State private var result: SuggestedItinerary?

    private enum Field { case party, prefs }
    @FocusState private var focusedField: Field?

    // Bounded date window: today … +10 years. Unbounded pickers allow absurd
    // dates and an out-of-order start...end range crashes the DatePicker.
    private var minDate: Date { Calendar.current.startOfDay(for: Date()) }
    private var maxDate: Date { Calendar.current.date(byAdding: .year, value: 10, to: minDate) ?? minDate }
    private var startRange: ClosedRange<Date> { minDate...maxDate }
    private var endRange: ClosedRange<Date> {
        let lo = min(max(startDate, minDate), maxDate)
        return lo...maxDate
    }

    struct SuggestedItinerary {
        let title: String
        let description: String
        let summary: String
        let resorts: [(name: String, days: Int, reason: String)]
    }

    var body: some View {
        Form {
            Section(language.t("itineraryAi.details")) {
                DatePicker(language.t("itineraryAi.startDate"), selection: $startDate, in: startRange, displayedComponents: .date)
                    .onChange(of: startDate) { _, newStart in
                        if endDate < newStart { endDate = newStart }
                        if endDate > maxDate { endDate = maxDate }
                    }
                DatePicker(language.t("itineraryAi.endDate"), selection: $endDate, in: endRange, displayedComponents: .date)
                Picker(language.t("itineraryAi.skillLevel"), selection: $skill) {
                    Text(language.t("search.beginner")).tag("beginner")
                    Text(language.t("search.intermediate")).tag("intermediate")
                    Text(language.t("search.advanced")).tag("advanced")
                    Text(language.t("search.expert")).tag("expert")
                }
                Picker(language.t("itineraryAi.budget"), selection: $budget) {
                    Text(language.t("search.budget")).tag("budget")
                    Text(language.t("search.moderate")).tag("moderate")
                    Text(language.t("search.premium")).tag("premium")
                    Text(language.t("search.luxury")).tag("luxury")
                }
                // Label + right-aligned value: with the field pre-filled ("2"),
                // a placeholder-only TextField never showed what the field means.
                HStack {
                    Text(language.t("itineraryAi.partySize"))
                    Spacer()
                    TextField("2", text: $partySize)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        .focused($focusedField, equals: .party)
                        // Digits only, max 2, and never 0 — a lone "0" resets to 1
                        // (party size of zero previously reached the AI unchecked).
                        .onChange(of: partySize) { _, v in
                            var s = String(v.filter(\.isNumber).prefix(2))
                            if let n = Int(s), n < 1 { s = "1" }
                            if s != v { partySize = s }
                        }
                }
                TextField(language.t("itineraryAi.additionalPrefsPlaceholder"), text: $prefs, axis: .vertical)
                    // Fixed 6-line reserve, NOT a 3...6 range: a ranged lineLimit
                    // on a vertical TextField inside a Form mis-measures the row
                    // once content exceeds the upper bound (hard lines OR soft
                    // wrap), rendering phantom blank rows below the text. A
                    // constant row height never re-measures, so the artifact
                    // can't occur; content beyond 6 lines scrolls in place.
                    .lineLimit(6, reservesSpace: true)
                    .focused($focusedField, equals: .prefs)
                    // Cap length, collapse runs of blank lines, and cap hard line
                    // breaks at 10 — the growing vertical field mis-renders stray
                    // empty rows below the text once content runs to many lines
                    // (blank OR full), so overflow lines fold into the last line.
                    .onChange(of: prefs) { _, v in
                        var s = String(v.prefix(500))
                        while s.contains("\n\n\n") {
                            s = s.replacingOccurrences(of: "\n\n\n", with: "\n\n")
                        }
                        let lines = s.components(separatedBy: "\n")
                        if lines.count > 10 {
                            s = lines.prefix(10).joined(separator: "\n") + " "
                                + lines.dropFirst(10).joined(separator: " ")
                        }
                        if s != v { prefs = s }
                    }
                Button {
                    Task { await generate() }
                } label: {
                    HStack {
                        if loading { ProgressView().padding(.trailing, 4) }
                        Label(loading ? language.t("itineraryAi.generating") : language.t("itineraryAi.getBtn"),
                              systemImage: "sparkles")
                    }
                }
                .disabled(loading)
            }

            if let r = result {
                Section(r.title) {
                    Text(r.description).font(.subheadline).foregroundStyle(.secondary)
                    ForEach(r.resorts, id: \.name) { entry in
                        // Tapping a suggested resort opens its detail page (rows
                        // were inert). The AI picks from our catalog, so match by
                        // name; unmatched names render as a plain row.
                        if let match = resortStore.resorts.first(where: {
                            $0.name.compare(entry.name, options: [.caseInsensitive]) == .orderedSame
                        }) {
                            NavigationLink(value: AppRoute.resortDetail(id: match.id)) {
                                suggestionRow(entry)
                            }
                        } else {
                            suggestionRow(entry)
                        }
                    }
                }
                Section(language.t("itineraryAi.tripSummary")) {
                    Text(r.summary).font(.subheadline)
                }
            } else if !loading {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(.purple)
                        Text(language.t("itineraryAi.emptyTitle")).font(.headline)
                        Text(language.t("itineraryAi.emptyDesc")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 20)
                }
            }
        }
        .navigationTitle(language.t("itineraryAi.title"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        // The suggestion text was generated by the AI in the previous language;
        // static UI strings switch instantly, so regenerate the AI content too.
        .onChange(of: language.current) { _, _ in
            if result != nil, !loading {
                Task { await generate() }
            }
        }
    }

    private func suggestionRow(_ entry: (name: String, days: Int, reason: String)) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(entry.name).font(.subheadline.bold())
                Spacer()
                Text("\(entry.days) \(entry.days == 1 ? language.t("common.day") : language.t("common.days"))")
                    .font(.caption).padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.purple.opacity(0.15), in: Capsule())
            }
            Text(entry.reason).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func generate() async {
        focusedField = nil   // dismiss the keyboard when the search kicks off
        loading = true
        defer { loading = false }
        // Party size sanitized to at least 1 (field guards input; this guards
        // an empty field too) and reflected back into the form.
        let size = max(1, min(99, Int(partySize) ?? 1))
        partySize = String(size)
        let days = max(1, Calendar.current.dateComponents([.day], from: startDate, to: endDate).day ?? 1)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let langInstruction = language.current == .zhTW
            ? "IMPORTANT: Write the title, description, summary and each resort reason in Traditional Chinese (繁體中文). Resort names may stay in English."
            : "Write all text fields in English."
        let topResorts = Array(resortStore.resorts.prefix(10)).map { r in
            ["name": r.name, "location": r.location, "rating": r.rating, "price_range": r.price_range, "best_for": r.bestForList] as [String: Any]
        }
        let resortJSON = (try? String(data: JSONSerialization.data(withJSONObject: topResorts, options: .prettyPrinted), encoding: .utf8)) ?? "[]"
        let prompt = """
Create a detailed ski trip itinerary for \(days) days starting \(f.string(from: startDate)).

\(langInstruction)

User preferences:
- Skill level: \(skill)
- Budget: \(budget)
- Party size: \(partySize) people
- Additional preferences: \(prefs)

Available ski resorts data:
\(resortJSON)

Return ONLY valid JSON with this structure:
{
  "title": "...",
  "description": "...",
  "resorts": [{ "name": "...", "days": 2, "reason": "..." }],
  "summary": "..."
}
"""
        let schema: [String: Any] = [
            "type": "object",
            "properties": [
                "title": ["type": "string"],
                "description": ["type": "string"],
                "resorts": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "name": ["type": "string"],
                            "days": ["type": "number"],
                            "reason": ["type": "string"],
                        ]
                    ]
                ],
                "summary": ["type": "string"],
            ]
        ]
        do {
            let resp = try await API.LLM.invoke(prompt: prompt, schema: schema)
            let title = resp["title"]?.stringValue ?? ""
            let desc = resp["description"]?.stringValue ?? ""
            let summary = resp["summary"]?.stringValue ?? ""
            let arr = resp["resorts"]?.arrayValue ?? []
            let entries: [(String, Int, String)] = arr.compactMap { v in
                guard let o = v.objectValue else { return nil }
                return (o["name"]?.stringValue ?? "", o["days"]?.intValue ?? 1, o["reason"]?.stringValue ?? "")
            }
            self.result = SuggestedItinerary(title: title, description: desc, summary: summary, resorts: entries)
        } catch {
            print("ai itin: \(error)")
        }
    }
}
