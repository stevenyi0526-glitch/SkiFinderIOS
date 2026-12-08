import SwiftUI

struct SearchFiltersBar: View {
    @Binding var searchQuery: String
    @Binding var region: String
    @Binding var priceRange: String
    @Binding var difficulty: String
    @Binding var japow: String
    @Binding var sortBy: String

    let regions: [String]
    @EnvironmentObject var language: LanguageManager
    @State private var showFilters = false

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(language.t("search.placeholder"), text: $searchQuery)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !searchQuery.isEmpty {
                    Button(action: { searchQuery = "" }) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                }
                Button(action: { withAnimation { showFilters.toggle() } }) {
                    Label(language.t("search.filters"), systemImage: "slider.horizontal.3")
                        .font(.caption)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(showFilters ? Color.accentColor : Color(.tertiarySystemBackground), in: Capsule())
                        .foregroundStyle(showFilters ? .white : .primary)
                        // Constrain the tap target to exactly the capsule so taps
                        // just above/below/around it are not misread as a press.
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(10)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

            if showFilters {
                VStack(spacing: 10) {
                    pickerRow(language.t("search.region"), $region, options: [("all", language.t("search.allRegions"))] + regions.map { ($0, language.term($0)) })
                    pickerRow(language.t("search.price"), $priceRange, options: [
                        ("all", language.t("search.allPrices")),
                        ("budget", language.t("search.budget")),
                        ("moderate", language.t("search.moderate")),
                        ("premium", language.t("search.premium")),
                        ("luxury", language.t("search.luxury")),
                    ])
                    pickerRow(language.t("search.difficulty"), $difficulty, options: [
                        ("all", language.t("search.allLevels")),
                        ("beginner", language.t("search.beginner")),
                        ("intermediate", language.t("search.intermediate")),
                        ("advanced", language.t("search.advanced")),
                        ("expert", language.t("search.expert")),
                    ])
                    pickerRow(language.t("search.japow"), $japow, options: [
                        ("all", language.t("search.allResortsOpt")),
                        ("japow", language.t("search.japowOpt")),
                    ])
                    pickerRow(language.t("search.sort"), $sortBy, options: [
                        ("none", language.t("search.noSort")),
                        ("rating_desc", language.t("search.ratingDesc")),
                        ("rating_asc", language.t("search.ratingAsc")),
                    ])
                    Button(role: .destructive, action: clearAll) {
                        Text(language.t("search.clearAll")).font(.caption)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func pickerRow(_ label: String, _ binding: Binding<String>, options: [(String, String)]) -> some View {
        HStack {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Spacer()
            Picker("", selection: binding) {
                ForEach(options, id: \.0) { pair in
                    Text(pair.1).tag(pair.0)
                }
            }
            .pickerStyle(.menu)
        }
    }

    private func clearAll() {
        searchQuery = ""; region = "all"; priceRange = "all"; difficulty = "all"; japow = "all"; sortBy = "none"
    }
}
