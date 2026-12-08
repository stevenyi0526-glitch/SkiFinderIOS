import SwiftUI

struct CompareResortsView: View {
    @EnvironmentObject var language: LanguageManager
    @EnvironmentObject var resortStore: ResortStore

    @State private var selected: [Resort] = []
    @State private var searchQuery = ""

    var filteredOptions: [Resort] {
        if searchQuery.isEmpty { return resortStore.resorts }
        let q = searchQuery.lowercased()
        return resortStore.resorts.filter {
            $0.name.lowercased().contains(q) || $0.location.lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(language.t("compare.title")).font(.title2.bold())
                Text(language.t("compare.subtitle")).font(.caption).foregroundStyle(.secondary)

                // Adder
                VStack(alignment: .leading, spacing: 10) {
                    Text(language.t("compare.addTitle")).font(.subheadline.bold())
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField(language.t("compare.searchPlaceholder"), text: $searchQuery)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !searchQuery.isEmpty {
                            Button { searchQuery = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(8)
                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(filteredOptions) { r in
                                Button {
                                    // Toggle: tapping an already-selected row
                                    // deselects it (QA: the first pick couldn't
                                    // be removed once added).
                                    if selected.contains(where: { $0.id == r.id }) {
                                        selected.removeAll { $0.id == r.id }
                                    } else {
                                        selected.append(r)
                                    }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(r.name).font(.subheadline.bold())
                                            Text("\(r.location), \(r.country)").font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        if selected.contains(where: { $0.id == r.id }) {
                                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                        } else {
                                            Image(systemName: "plus.circle").foregroundStyle(.accent)
                                        }
                                    }
                                    .padding(8)
                                    .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 280)
                }
                .padding(12).background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                if selected.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "rectangle.on.rectangle.angled").font(.largeTitle).foregroundStyle(.secondary)
                        Text(language.t("compare.emptyTitle")).font(.headline)
                        Text(language.t("compare.emptyDesc")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(40)
                } else {
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(selected) { r in
                                compareCard(r)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .navigationTitle(language.t("nav.compare"))
        .toolbar { ToolbarItem(placement: .topBarTrailing) { LanguageMenu() } }
    }

    private func compareCard(_ r: Resort) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                // Reserve two lines so a wrapping name doesn't push this card's
                // rows out of line with the neighboring card's.
                Text(r.name).font(.subheadline.bold())
                    .lineLimit(2, reservesSpace: true)
                Spacer()
                Button(action: { selected.removeAll { $0.id == r.id } }) {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        // Full 44pt (HIG-minimum) hit area — the bare 17pt glyph
                        // was easy to miss, which read as "can't remove".
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            AsyncRemoteImage(url: r.image_url).frame(height: 120).clipShape(RoundedRectangle(cornerRadius: 10))
            row(language.t("compare.rating"), String(format: "%.1f", r.rating))
            row(language.t("compare.priceRange"), language.term(r.price_range.capitalized))
            row(language.t("compare.peakElevation"), "\(r.elevation_peak)m")
            row(language.t("compare.skiableTerrain"), "\(r.skiable_terrain) ac")
            row(language.t("compare.totalRuns"), "\(r.total_runs)")
            row(language.t("compare.beginnerRuns"), "\(r.beginner_runs)")
            row(language.t("compare.intermediateRuns"), "\(r.intermediate_runs)")
            row(language.t("compare.advancedRuns"), "\(r.advanced_runs)")
            row(language.t("compare.skiLifts"), "\(r.lifts)")
            row(language.t("compare.annualSnowfall"), "\(r.annual_snowfall) in")
            if r.amenitiesList.isEmpty {
                Text(language.t("compare.noAmenities")).font(.caption).foregroundStyle(.secondary)
            } else {
                Text(language.t("compare.amenities")).font(.caption.bold())
                FlowLayout(items: r.amenitiesList.map { language.term($0) })
            }
        }
        .padding(12)
        .frame(width: 260)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Text(v).font(.caption.bold())
        }
    }
}

struct FlowLayout: View {
    let items: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(items, id: \.self) { Tag(text: $0, color: .gray) }
        }
    }
}
