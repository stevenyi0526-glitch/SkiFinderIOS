import SwiftUI

struct ResortStatsView: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager

    var body: some View {
        let items: [(String, String, String, Color)] = [
            ("arrow.up.right", language.t("stats.peakElevation"), "\(resort.elevation_peak)m", .blue),
            ("arrow.down.right", language.t("stats.baseElevation"), "\(resort.elevation_base)m", .indigo),
            ("snowflake", language.t("stats.annualSnowfall"), "\(resort.annual_snowfall) in", .cyan),
            ("square.grid.3x3", language.t("stats.skiableTerrain"), "\(resort.skiable_terrain) ac", .purple),
        ]
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach(items, id: \.1) { item in
                HStack(spacing: 12) {
                    Image(systemName: item.0)
                        .foregroundStyle(item.3)
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(item.3.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.1).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(item.2).font(.headline)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 0)
                }
                // Fill the cell so both columns in a row share one height and the
                // label/value baselines line up even when one label is longer.
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .padding(12)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }
}

struct TrailMap: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager
    var body: some View {
        let total = max(1, resort.beginner_runs + resort.intermediate_runs + resort.advanced_runs)
        VStack(alignment: .leading, spacing: 12) {
            Text(language.t("trail.title")).font(.headline)
            row(label: language.t("search.beginner"), count: resort.beginner_runs, total: total, color: .green)
            row(label: language.t("search.intermediate"), count: resort.intermediate_runs, total: total, color: .blue)
            row(label: language.t("search.advanced"), count: resort.advanced_runs, total: total, color: .red)
            Divider()
            HStack {
                Text(language.t("trail.totalRuns")).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Text("\(resort.total_runs)").font(.headline)
            }
            HStack {
                Text(language.t("trail.skiLifts")).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Text("\(resort.lifts)").font(.headline)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder
    private func row(label: String, count: Int, total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.subheadline)
                Spacer()
                Text("\(count) \(language.t("trail.runsSuffix"))").font(.caption).foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.tertiarySystemBackground))
                    Capsule().fill(color)
                        .frame(width: geo.size.width * CGFloat(Double(count) / Double(max(1, total))))
                }
            }
            .frame(height: 8)
        }
    }
}
