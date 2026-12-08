import SwiftUI

struct WeatherCard: View {
    let resortId: String
    @State private var weather: WeatherData?
    @State private var isLoading = false
    @State private var error: String?
    @EnvironmentObject var language: LanguageManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(language.t("weather.title"), systemImage: "cloud.snow.fill")
                    .font(.headline)
                Spacer()
                Button(action: { Task { await load() } }) {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isLoading)
            }
            if let w = weather {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    statBox("thermometer", language.t("weather.temperature"), w.temperature.map { String(format: "%.1f°C", $0) } ?? "—")
                    statBox("cloud.fill", language.t("weather.conditions"), w.conditions)
                    statBox("snowflake", language.t("weather.snowfall"), w.dailySnowfall.map { String(format: "%.1f cm", $0) } ?? "—")
                    statBox("wind", language.t("weather.windSpeed"), w.windSpeed.map { String(format: "%.0f km/h", $0) } ?? "—")
                    statBox("humidity", language.t("weather.humidity"), w.humidity.map { String(format: "%.0f%%", $0) } ?? "—")
                    statBox("sun.max", language.t("weather.uv"), w.uvIndex.map { String(format: "%.1f", $0) } ?? "—")
                }
                if let updated = w.lastUpdated {
                    Text("\(language.t("weather.lastUpdated")): \(updated)")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            } else if isLoading {
                ProgressView().frame(maxWidth: .infinity, alignment: .center)
            } else if error != nil {
                Text(language.t("weather.unavailable")).foregroundStyle(.secondary).font(.subheadline)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        // Load once. `.task` re-fires when the view reappears after a pushed
        // child is popped; reloading collapsed this card and shifted the
        // restored scroll position. The refresh button still reloads on demand.
        .task { if weather == nil { await load() } }
    }

    private func statBox(_ icon: String, _ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(.blue)
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            Text(value).font(.subheadline.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func load() async {
        isLoading = true; error = nil
        do {
            let resp = try await API.Weather.get(resortId: resortId)
            self.weather = resp.data
        } catch is CancellationError {
            // Cancelled by navigation — retry silently on the next appearance.
        } catch let e as URLError where e.code == .cancelled {
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
