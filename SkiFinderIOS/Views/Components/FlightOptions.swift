import SwiftUI

struct FlightOptions: View {
    let resort: Resort
    @EnvironmentObject var language: LanguageManager
    @State private var departure: String = "HKG"        // resolved IATA code (used for search)
    @State private var departureText: String = "HKG"    // what the user types (code or city name)
    @FocusState private var departureFocused: Bool
    @State private var date: Date = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    @State private var cabin: String = "economy"
    @State private var adults: Int = 1
    @State private var children: Int = 0
    @State private var loading = false
    @State private var error: String?
    @State private var results: [AireaseFlight]?

    private var arrival: String { resort.airport_code }

    /// Bookable window: today through ~11 months out. Airlines don't sell
    /// beyond this, and a far-future date (e.g. 2050) made the API return an
    /// unfriendly "invalid/incomplete response" error.
    private var dateRange: ClosedRange<Date> {
        let today = Calendar.current.startOfDay(for: Date())
        let maxD = Calendar.current.date(byAdding: .day, value: 331, to: today) ?? today
        return today...maxD
    }

    private var dateString: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        return f.string(from: date)
    }

    private var externalURL: URL? {
        // Build the flight-results URL directly with the departure the user
        // typed; the /external/ski deep-link would otherwise resolve the
        // departure via geolocation and ignore it.
        var c = URLComponents(string: "https://airease.ai/flights")
        c?.queryItems = [
            URLQueryItem(name: "to", value: arrival),
            URLQueryItem(name: "from", value: departure.uppercased()),
            URLQueryItem(name: "date", value: dateString),
            URLQueryItem(name: "cabin", value: cabin),
            URLQueryItem(name: "adults", value: String(adults)),
            URLQueryItem(name: "children", value: String(children)),
            URLQueryItem(name: "sortBy", value: "score"),
            URLQueryItem(name: "source", value: "skifinder"),
            URLQueryItem(name: "resortName", value: resort.name),
        ]
        return c?.url
    }

    var body: some View {
        if arrival.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                header
                form
                if let e = error {
                    Text(e)
                        .font(.caption).foregroundStyle(.red)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                }
                if let r = results {
                    if r.isEmpty {
                        Text(language.t("flights.empty"))
                            .font(.subheadline).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                    } else {
                        ForEach(r.prefix(5), id: \.id) { f in
                            FlightRow(flight: f)
                        }
                        if let url = externalURL {
                            Link(destination: url) {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.up.forward.square")
                                    Text(language.t("flights.openInAirease")).font(.subheadline.bold())
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "airplane.departure")
                .foregroundStyle(.orange)
                .padding(8)
                .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(language.t("flights.title")).font(.headline)
                HStack(spacing: 4) {
                    Text(language.t("flights.subtitle")).font(.caption).foregroundStyle(.secondary)
                    Text(arrival).font(.caption.bold())
                    Text("· \(resort.airport_name)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }

    private var departureSuggestions: [Airport] {
        let q = departureText.trimmingCharacters(in: .whitespaces)
        guard departureFocused, !q.isEmpty else { return [] }
        // Hide once the text already equals the resolved code (a pick was made).
        if q.uppercased() == departure && q.count == 3 { return [] }
        return AirportCatalog.search(q, limit: 6)
    }

    private var form: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                fieldBox(label: language.t("flights.from")) {
                    // Accepts a 3-letter IATA code OR a city name (English or
                    // Chinese) — matches show below and fill the code on tap.
                    TextField(language.t("flights.fromHint"), text: $departureText)
                        .autocorrectionDisabled(true)
                        .focused($departureFocused)
                        .onChange(of: departureText) { _, v in
                            let code = v.uppercased().filter { $0.isASCII && $0.isLetter }
                            if code.count == 3 && v.count <= 4 {
                                departure = code
                                if departureText != code { departureText = code }
                            }
                        }
                        .font(.subheadline)
                }
                fieldBox(label: language.t("flights.date")) {
                    DatePicker("", selection: $date, in: dateRange, displayedComponents: .date)
                        .labelsHidden()
                        .scaleEffect(0.9, anchor: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !departureSuggestions.isEmpty {
                VStack(spacing: 0) {
                    ForEach(departureSuggestions) { a in
                        Button {
                            departure = a.code
                            departureText = a.code
                            departureFocused = false
                        } label: {
                            HStack(spacing: 8) {
                                Text(a.code).font(.caption.bold().monospaced())
                                    .frame(width: 38, alignment: .leading)
                                Text(language.current == .zhTW ? a.zh : a.en)
                                    .font(.caption).foregroundStyle(.primary)
                                Spacer(minLength: 4)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if a.id != departureSuggestions.last?.id { Divider() }
                    }
                }
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(.separator), lineWidth: 0.5))
            }
            HStack(spacing: 10) {
                fieldBox(label: language.t("flights.cabin")) {
                    Menu {
                        Button(language.t("flights.economy")) { cabin = "economy" }
                        Button(language.t("flights.business")) { cabin = "business" }
                        Button(language.t("flights.first")) { cabin = "first" }
                    } label: {
                        HStack {
                            Text(language.t("flights.\(cabin)")).font(.subheadline)
                            Spacer()
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            HStack(spacing: 10) {
                fieldBox(label: language.t("flights.adults")) {
                    Stepper(value: $adults, in: 1...9) {
                        Text("\(adults)").font(.subheadline.bold()).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                fieldBox(label: language.t("flights.children")) {
                    Stepper(value: $children, in: 0...8) {
                        Text("\(children)").font(.subheadline.bold()).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            Button {
                Task { await search() }
            } label: {
                HStack(spacing: 6) {
                    if loading { ProgressView().controlSize(.small).tint(.white) }
                    else { Image(systemName: "airplane") }
                    Text(language.t("flights.search")).font(.subheadline.bold())
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Color.orange, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(loading || departure.count != 3)
            .opacity((loading || departure.count != 3) ? 0.6 : 1.0)
        }
    }

    private func fieldBox<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 8).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func search() async {
        guard !arrival.isEmpty else { error = language.t("flights.noAirport"); return }
        // Guard the date even though the picker constrains it, so a stale/edge
        // value can't query a departed or too-distant date (friendly message
        // instead of the API's raw "invalid/incomplete response").
        let picked = Calendar.current.startOfDay(for: date)
        if picked < dateRange.lowerBound { error = language.t("flights.pastDate"); return }
        if picked > dateRange.upperBound { error = language.t("flights.dateTooFar"); return }
        // Keep previous results visible during a re-search: clearing them
        // up-front collapsed the card and destabilized the page's scroll
        // position; the new response replaces them when it arrives.
        loading = true; error = nil
        defer { loading = false }
        do {
            let resp = try await API.Airease.search(
                departureCode: departure,
                arrivalCode: arrival,
                date: dateString,
                cabin: cabin,
                adults: adults,
                children: children
            )
            results = (resp.flights ?? []).map { $0.flight }
        } catch let e as APIError {
            self.error = e.errorDescription
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct FlightRow: View {
    let flight: AireaseFlight

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(flight.flightNumber ?? flight.airlineCode ?? "")
                    .font(.caption.monospaced().bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color(.tertiarySystemFill), in: Capsule())
                Text(flight.airline ?? "").font(.subheadline.bold()).lineLimit(1)
                if let m = flight.aircraftModel, !m.isEmpty {
                    Text(m).font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 6) {
                    timeBlock(time: flight.departureTime, code: flight.departureAirportCode, alignment: .trailing)
                    Image(systemName: "airplane").font(.caption2).foregroundStyle(.secondary)
                    timeBlock(time: flight.arrivalTime, code: flight.arrivalAirportCode, alignment: .leading)
                }
                HStack(spacing: 8) {
                    if let d = flight.durationMinutes {
                        Label(formatDuration(d), systemImage: "clock")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    if let s = flight.stops {
                        Text(s == 0 ? "Nonstop" : "\(s) stops").font(.caption2).foregroundStyle(.secondary)
                    }
                    if let p = flight.price {
                        Text("$\(Int(p.rounded()))")
                            .font(.subheadline.bold()).foregroundStyle(.orange)
                    }
                }
            }
        }
        .padding(10)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10))
    }

    private func timeBlock(time: String?, code: String?, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(formatTime(time)).font(.caption.bold().monospacedDigit())
            Text(code ?? "").font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func formatTime(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "" }
        let isoF = ISO8601DateFormatter()
        isoF.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = isoF.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        guard let date else { return iso }
        let f = DateFormatter()
        f.dateFormat = "MMM d, HH:mm"
        return f.string(from: date)
    }

    private func formatDuration(_ mins: Int) -> String {
        let h = mins / 60, m = mins % 60
        return "\(h)h \(m)m"
    }
}

// MARK: - Airport autocomplete

struct Airport: Identifiable, Hashable {
    let code: String   // IATA
    let en: String     // English city / airport name
    let zh: String     // Traditional Chinese
    var id: String { code }
}

/// Curated catalog of major departure/arrival airports so the flight form can
/// resolve a typed city name (English or Chinese) to its IATA code. Not
/// exhaustive — covers common hubs plus the resort regions in this app.
enum AirportCatalog {
    static func search(_ query: String, limit: Int = 6) -> [Airport] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let q = trimmed.lowercased()
        return Array(all.filter {
            $0.code.lowercased().hasPrefix(q) ||
            $0.en.lowercased().contains(q) ||
            $0.zh.contains(trimmed)
        }.prefix(limit))
    }

    static let all: [Airport] = [
        // Greater China / HK / Taiwan
        .init(code: "HKG", en: "Hong Kong", zh: "香港"),
        .init(code: "MFM", en: "Macau", zh: "澳門"),
        .init(code: "TPE", en: "Taipei (Taoyuan)", zh: "台北 桃園"),
        .init(code: "TSA", en: "Taipei (Songshan)", zh: "台北 松山"),
        .init(code: "KHH", en: "Kaohsiung", zh: "高雄"),
        .init(code: "RMQ", en: "Taichung", zh: "台中"),
        .init(code: "PEK", en: "Beijing (Capital)", zh: "北京 首都"),
        .init(code: "PKX", en: "Beijing (Daxing)", zh: "北京 大興"),
        .init(code: "PVG", en: "Shanghai (Pudong)", zh: "上海 浦東"),
        .init(code: "SHA", en: "Shanghai (Hongqiao)", zh: "上海 虹橋"),
        .init(code: "CAN", en: "Guangzhou", zh: "廣州"),
        .init(code: "SZX", en: "Shenzhen", zh: "深圳"),
        .init(code: "CTU", en: "Chengdu", zh: "成都"),
        .init(code: "CKG", en: "Chongqing", zh: "重慶"),
        .init(code: "XIY", en: "Xi'an", zh: "西安"),
        .init(code: "HGH", en: "Hangzhou", zh: "杭州"),
        .init(code: "NKG", en: "Nanjing", zh: "南京"),
        .init(code: "XMN", en: "Xiamen", zh: "廈門"),
        .init(code: "TAO", en: "Qingdao", zh: "青島"),
        .init(code: "DLC", en: "Dalian", zh: "大連"),
        .init(code: "TSN", en: "Tianjin", zh: "天津"),
        // Japan / Korea
        .init(code: "NRT", en: "Tokyo (Narita)", zh: "東京 成田"),
        .init(code: "HND", en: "Tokyo (Haneda)", zh: "東京 羽田"),
        .init(code: "KIX", en: "Osaka (Kansai)", zh: "大阪 關西"),
        .init(code: "ITM", en: "Osaka (Itami)", zh: "大阪 伊丹"),
        .init(code: "NGO", en: "Nagoya", zh: "名古屋"),
        .init(code: "FUK", en: "Fukuoka", zh: "福岡"),
        .init(code: "CTS", en: "Sapporo (New Chitose)", zh: "札幌 新千歲"),
        .init(code: "OKA", en: "Okinawa", zh: "沖繩"),
        .init(code: "ICN", en: "Seoul (Incheon)", zh: "首爾 仁川"),
        .init(code: "GMP", en: "Seoul (Gimpo)", zh: "首爾 金浦"),
        .init(code: "PUS", en: "Busan", zh: "釜山"),
        .init(code: "CJU", en: "Jeju", zh: "濟州"),
        // Southeast / South Asia
        .init(code: "SIN", en: "Singapore", zh: "新加坡"),
        .init(code: "BKK", en: "Bangkok (Suvarnabhumi)", zh: "曼谷 素萬那普"),
        .init(code: "DMK", en: "Bangkok (Don Mueang)", zh: "曼谷 廊曼"),
        .init(code: "HKT", en: "Phuket", zh: "普吉島"),
        .init(code: "KUL", en: "Kuala Lumpur", zh: "吉隆坡"),
        .init(code: "MNL", en: "Manila", zh: "馬尼拉"),
        .init(code: "CGK", en: "Jakarta", zh: "雅加達"),
        .init(code: "DPS", en: "Bali (Denpasar)", zh: "峇里島"),
        .init(code: "SGN", en: "Ho Chi Minh City", zh: "胡志明市"),
        .init(code: "HAN", en: "Hanoi", zh: "河內"),
        .init(code: "DAD", en: "Da Nang", zh: "峴港"),
        .init(code: "DEL", en: "Delhi", zh: "德里"),
        .init(code: "BOM", en: "Mumbai", zh: "孟買"),
        // Middle East
        .init(code: "DXB", en: "Dubai", zh: "杜拜"),
        .init(code: "AUH", en: "Abu Dhabi", zh: "阿布達比"),
        .init(code: "DOH", en: "Doha", zh: "多哈"),
        .init(code: "IST", en: "Istanbul", zh: "伊斯坦堡"),
        // Europe (incl. ski regions)
        .init(code: "LHR", en: "London (Heathrow)", zh: "倫敦 希斯洛"),
        .init(code: "LGW", en: "London (Gatwick)", zh: "倫敦 蓋特威克"),
        .init(code: "CDG", en: "Paris (Charles de Gaulle)", zh: "巴黎 戴高樂"),
        .init(code: "ORY", en: "Paris (Orly)", zh: "巴黎 奧利"),
        .init(code: "FRA", en: "Frankfurt", zh: "法蘭克福"),
        .init(code: "MUC", en: "Munich", zh: "慕尼黑"),
        .init(code: "AMS", en: "Amsterdam", zh: "阿姆斯特丹"),
        .init(code: "MAD", en: "Madrid", zh: "馬德里"),
        .init(code: "BCN", en: "Barcelona", zh: "巴塞隆納"),
        .init(code: "FCO", en: "Rome", zh: "羅馬"),
        .init(code: "MXP", en: "Milan (Malpensa)", zh: "米蘭 馬爾彭薩"),
        .init(code: "VCE", en: "Venice", zh: "威尼斯"),
        .init(code: "TRN", en: "Turin", zh: "杜林"),
        .init(code: "ZRH", en: "Zurich", zh: "蘇黎世"),
        .init(code: "GVA", en: "Geneva", zh: "日內瓦"),
        .init(code: "VIE", en: "Vienna", zh: "維也納"),
        .init(code: "INN", en: "Innsbruck", zh: "因斯布魯克"),
        .init(code: "LYS", en: "Lyon", zh: "里昂"),
        .init(code: "CPH", en: "Copenhagen", zh: "哥本哈根"),
        .init(code: "OSL", en: "Oslo", zh: "奧斯陸"),
        .init(code: "ARN", en: "Stockholm", zh: "斯德哥爾摩"),
        .init(code: "HEL", en: "Helsinki", zh: "赫爾辛基"),
        // North America (incl. ski regions)
        .init(code: "JFK", en: "New York (JFK)", zh: "紐約 甘迺迪"),
        .init(code: "EWR", en: "New York (Newark)", zh: "紐約 紐華克"),
        .init(code: "LAX", en: "Los Angeles", zh: "洛杉磯"),
        .init(code: "SFO", en: "San Francisco", zh: "舊金山"),
        .init(code: "SEA", en: "Seattle", zh: "西雅圖"),
        .init(code: "ORD", en: "Chicago", zh: "芝加哥"),
        .init(code: "DEN", en: "Denver", zh: "丹佛"),
        .init(code: "SLC", en: "Salt Lake City", zh: "鹽湖城"),
        .init(code: "BOS", en: "Boston", zh: "波士頓"),
        .init(code: "LAS", en: "Las Vegas", zh: "拉斯維加斯"),
        .init(code: "RNO", en: "Reno (Lake Tahoe)", zh: "里諾 太浩湖"),
        .init(code: "YVR", en: "Vancouver", zh: "溫哥華"),
        .init(code: "YYZ", en: "Toronto", zh: "多倫多"),
        .init(code: "YYC", en: "Calgary", zh: "卡加利"),
        .init(code: "YLW", en: "Kelowna", zh: "基隆拿"),
        // Oceania
        .init(code: "SYD", en: "Sydney", zh: "雪梨"),
        .init(code: "MEL", en: "Melbourne", zh: "墨爾本"),
        .init(code: "BNE", en: "Brisbane", zh: "布里斯本"),
        .init(code: "AKL", en: "Auckland", zh: "奧克蘭"),
        .init(code: "CHC", en: "Christchurch", zh: "基督城"),
    ]
}
