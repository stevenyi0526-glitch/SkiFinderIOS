import SwiftUI

/// "Connect to AirEase" deep link button — mirrors the web client's
/// `https://airease.ai/external/ski?resort=...&arrival=...` external link.
struct AireaseButton: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager

    private var url: URL? {
        var comps = URLComponents(string: "https://airease.ai/external/ski")
        var items = [URLQueryItem(name: "resort", value: resort.name)]
        if !resort.airport_code.isEmpty {
            items.append(URLQueryItem(name: "arrival", value: resort.airport_code))
        }
        comps?.queryItems = items
        return comps?.url
    }

    var body: some View {
        if let u = url {
            Link(destination: u) {
                HStack(spacing: 6) {
                    Image(systemName: "airplane.departure")
                    Text(language.t("detail.bookFlight"))
                        .font(.caption.bold())
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(.orange, in: Capsule())
                .foregroundStyle(.white)
            }
        }
    }
}
