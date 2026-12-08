import SwiftUI

struct ItineraryView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var itineraries: ItineraryStore
    @EnvironmentObject var resortStore: ResortStore

    @State private var showForm = false
    @State private var editingId: String?

    @State private var title = ""
    @State private var desc = ""
    @State private var startDate = Date()
    @State private var endDate = Date()
    @State private var resortPlan: [Itinerary.ResortEntry] = []
    @State private var submitError: String?
    @State private var saving = false
    @State private var showLeaveConfirm = false
    @Environment(\.dismiss) private var dismiss

    /// The open form has content the user would lose by navigating away.
    private var formDirty: Bool {
        showForm && (!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     || !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                     || !resortPlan.isEmpty)
    }
    /// Mirrors the save button's enabled state — offered in the leave prompt.
    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && plannedDays <= tripDays
    }

    /// Backend rejects longer titles (422); cap as the user types so creation
    /// can't fail silently on a pasted wall of text.
    private let titleMaxLength = 120

    /// Whole-trip length in days (inclusive of both endpoints, min 1).
    private var tripDays: Int {
        let cal = Calendar.current
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: startDate),
                                   to: cal.startOfDay(for: endDate)).day ?? 0
        return max(1, d + 1)
    }
    /// Sum of days across the planned resorts — must not exceed `tripDays`.
    private var plannedDays: Int { resortPlan.reduce(0) { $0 + $1.days } }

    // Bounded, always-valid date range: today … +10 years. Unbounded pickers let
    // users pick absurd dates (e.g. year 4001), and an out-of-order `start...end`
    // range crashes the DatePicker's ClosedRange. These keep both pickers safe.
    private var minDate: Date { Calendar.current.startOfDay(for: Date()) }
    private var maxDate: Date { Calendar.current.date(byAdding: .year, value: 10, to: minDate) ?? minDate }
    private var startRange: ClosedRange<Date> { minDate...maxDate }
    private var endRange: ClosedRange<Date> {
        // Lower bound clamped into [minDate, maxDate] so lo <= maxDate always holds
        // (a ClosedRange with lowerBound > upperBound is a hard crash).
        let lo = min(max(startDate, minDate), maxDate)
        return lo...maxDate
    }
    private func clampDate(_ d: Date, _ lo: Date, _ hi: Date) -> Date { min(max(d, lo), hi) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(language.t("itinerary.title")).font(.title2.bold())
                    Spacer()
                    Button { resetForm(); showForm = true } label: {
                        Label(language.t("itinerary.newBtn"), systemImage: "plus.circle.fill")
                    }
                }

                if showForm { formView }

                if itineraries.itineraries.isEmpty {
                    Text(language.t("itinerary.empty"))
                        .font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity).padding(40)
                } else {
                    // The itinerary open in the edit form is represented by the
                    // form itself — listing its card too read as a duplicate.
                    ForEach(itineraries.itineraries.filter { $0.id != editingId }) { it in
                        itineraryCard(it)
                    }
                }
            }
            .padding(16)
        }
        .navigationTitle(language.t("nav.itineraries"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
        // With unsaved form content, swap the system back button for one that
        // asks save/discard/stay first — otherwise a stray back tap silently
        // throws the draft away.
        .navigationBarBackButtonHidden(formDirty)
        .toolbar {
            if formDirty {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showLeaveConfirm = true } label: {
                        Image(systemName: "chevron.left").fontWeight(.semibold)
                    }
                }
            }
        }
        .alert(language.t("itinerary.leaveTitle"), isPresented: $showLeaveConfirm) {
            if canSave {
                Button(language.t("itinerary.saveAndLeave")) {
                    Task {
                        await submit()
                        if submitError == nil { dismiss() }
                    }
                }
            }
            Button(language.t("itinerary.discardAndLeave"), role: .destructive) {
                resetForm(); showForm = false; dismiss()
            }
            Button(language.t("common.cancel"), role: .cancel) { }
        }
        .task { await itineraries.refresh() }
    }

    @ViewBuilder
    private var formView: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(language.t("itinerary.tripName"), text: $title)
                .textFieldStyle(.roundedBorder)
                .onChange(of: title) { _, v in
                    if v.count > titleMaxLength { title = String(v.prefix(titleMaxLength)) }
                }
            TextField(language.t("itinerary.tripDesc"), text: $desc, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                // Cap length and collapse runs of blank lines — repeated pastes
                // made the growing field balloon the form layout.
                .onChange(of: desc) { _, v in
                    var s = String(v.prefix(500))
                    while s.contains("\n\n\n") {
                        s = s.replacingOccurrences(of: "\n\n\n", with: "\n\n")
                    }
                    if s != v { desc = s }
                }
            // Each date on its own row with the label beside a hidden-label
            // picker. Two labelled pickers side-by-side previously squeezed the
            // field names into unreadable vertical text (and broke at large fonts).
            VStack(spacing: 10) {
                HStack {
                    Text(language.t("itineraryAi.startDate")).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    DatePicker("", selection: $startDate, in: startRange, displayedComponents: .date)
                        .labelsHidden()
                }
                HStack {
                    Text(language.t("itineraryAi.endDate")).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    DatePicker("", selection: $endDate, in: endRange, displayedComponents: .date)
                        .labelsHidden()
                }
            }
            // Keep the end date within [start, maxDate]. The end picker's `in:`
            // range constrains its UI, but doesn't move the bound value — so
            // pushing the start past the end previously left end < start.
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart { endDate = newStart }
                if endDate > maxDate { endDate = maxDate }
            }
            Text(language.t("itinerary.addResorts")).font(.caption.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(resortStore.resorts) { r in
                        let added = resortPlan.contains(where: { $0.resort_id == r.id })
                        Button {
                            // Toggle: tap removes an already-added resort (the
                            // chip previously stayed highlighted but dead). Adding
                            // still requires unallocated trip days.
                            if added {
                                resortPlan.removeAll { $0.resort_id == r.id }
                            } else if plannedDays < tripDays {
                                resortPlan.append(.init(resort_id: r.id, resort_name: r.name, days: 1))
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if added { Image(systemName: "checkmark").font(.caption2.bold()) }
                                Text(r.name).font(.caption)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(added ? Color.accentColor.opacity(0.18) : Color(.tertiarySystemBackground), in: Capsule())
                            .foregroundStyle(added ? Color.accentColor : .primary)
                        }
                    }
                }
            }
            ForEach(resortPlan) { entry in
                HStack {
                    Text(entry.resort_name).font(.subheadline)
                    Spacer()
                    // Upper bound = this entry's days + whatever trip time is still
                    // unallocated, so the total can never exceed the trip length.
                    Stepper(value: binding(for: entry).days,
                            in: 1...max(entry.days, entry.days + (tripDays - plannedDays))) {
                        Text("\(entry.days) \(entry.days == 1 ? language.t("common.day") : language.t("common.days"))")
                            .font(.caption)
                    }
                    .fixedSize()
                    Button(role: .destructive, action: { resortPlan.removeAll { $0.resort_id == entry.resort_id } }) {
                        Image(systemName: "trash").foregroundStyle(.red)
                    }
                }
                .padding(8).background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }
            if plannedDays > tripDays {
                // Reachable when dates shrink after days were allocated.
                Label("\(language.t("itinerary.daysExceed")) (\(plannedDays)/\(tripDays))",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.red)
            }
            if let submitError {
                Text(submitError)
                    .font(.caption).foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button(language.t("common.cancel")) { resetForm(); showForm = false }
                Button {
                    Task { await submit() }
                } label: {
                    HStack(spacing: 6) {
                        if saving { ProgressView().controlSize(.small) }
                        Text(editingId == nil ? language.t("itinerary.create") : language.t("itinerary.update"))
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(saving || !canSave)
            }
        }
        .padding(14).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func binding(for entry: Itinerary.ResortEntry) -> Binding<Itinerary.ResortEntry> {
        Binding(
            get: { resortPlan.first(where: { $0.resort_id == entry.resort_id }) ?? entry },
            set: { new in
                if let idx = resortPlan.firstIndex(where: { $0.resort_id == entry.resort_id }) {
                    resortPlan[idx] = new
                }
            }
        )
    }

    private func itineraryCard(_ it: Itinerary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(it.title).font(.headline)
                Spacer()
                Text(statusLabel(it.status)).font(.caption).padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color.accentColor.opacity(0.15), in: Capsule())
            }
            HStack {
                Image(systemName: "calendar").foregroundStyle(.secondary)
                Text("\(it.start_date) → \(it.end_date)").font(.caption).foregroundStyle(.secondary)
            }
            if !it.description.isEmpty { Text(it.description).font(.subheadline) }
            ForEach(it.resortEntries) { e in
                HStack {
                    Image(systemName: "mappin.circle").foregroundStyle(.secondary)
                    Text(e.resort_name).font(.caption)
                    Spacer()
                    Text("\(e.days) \(e.days == 1 ? language.t("common.day") : language.t("common.days"))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button(language.t("common.edit")) {
                    editingId = it.id
                    title = it.title; desc = it.description
                    // Clamp loaded dates into the valid window so an out-of-range
                    // saved record can't crash the pickers.
                    let s = clampDate(parseDate(it.start_date) ?? minDate, minDate, maxDate)
                    startDate = s
                    endDate = clampDate(parseDate(it.end_date) ?? s, s, maxDate)
                    resortPlan = it.resortEntries
                    showForm = true
                }
                Button(language.t("common.delete"), role: .destructive) {
                    // If this itinerary is open in the edit form, close the form —
                    // otherwise the user could keep editing a deleted record and
                    // "update" it into a silent 404.
                    if editingId == it.id { resetForm(); showForm = false }
                    Task { await itineraries.delete(id: it.id) }
                }
            }
            .buttonStyle(.bordered)
            .font(.caption)
        }
        .padding(14).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func submit() async {
        // In-flight guard: a double-tap on Create fired two requests and made
        // the itinerary twice. The button is also disabled while saving.
        guard !saving else { return }
        saving = true
        defer { saving = false }
        submitError = nil
        // Reject duplicate trip names (QA: creating "1" twice produced two
        // identical itineraries with no warning). Editing keeps its own name.
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if itineraries.itineraries.contains(where: {
            $0.id != editingId &&
            $0.title.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(trimmedTitle) == .orderedSame
        }) {
            submitError = language.t("itinerary.duplicateTitle")
            return
        }
        let resortJSON: [JSONValue] = resortPlan.map { e in
            .object([
                "resort_id": .string(e.resort_id),
                "resort_name": .string(e.resort_name),
                "days": .int(e.days),
            ])
        }
        // Guarantee end >= start on save regardless of edit order.
        let safeEnd = max(endDate, startDate)
        // Persist trimmed values — a leading-space title used to be saved verbatim.
        let body = ItineraryWrite(title: String(trimmedTitle.prefix(titleMaxLength)),
                                  description: desc.trimmingCharacters(in: .whitespacesAndNewlines),
                                  start_date: isoDate(startDate),
                                  end_date: isoDate(safeEnd),
                                  status: "planned",
                                  resorts: resortJSON)
        // Surface failures (network down, record deleted elsewhere, server
        // validation) instead of closing the form as if the save succeeded.
        do {
            if let id = editingId {
                try await itineraries.updateThrowing(id: id, body)
            } else {
                try await itineraries.createThrowing(body)
            }
            resetForm()
            showForm = false
        } catch let e as APIError {
            submitError = e.detail ?? language.t("common.networkError")
        } catch {
            submitError = language.t("common.networkError")
        }
    }

    private func resetForm() {
        editingId = nil; title = ""; desc = ""; startDate = Date(); endDate = Date(); resortPlan = []
        submitError = nil
    }

    /// Localized itinerary status (the raw value like "planned" is stored on the
    /// server). Falls back to the capitalized raw value for unknown statuses.
    private func statusLabel(_ s: String) -> String {
        let key = "itinerary.status.\(s.lowercased())"
        let v = language.t(key)
        return v == key ? s.capitalized : v
    }

    private func isoDate(_ d: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private func parseDate(_ s: String) -> Date? {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)
    }
}
