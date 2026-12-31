import SwiftUI
@preconcurrency import CoreLocation

struct WeatherResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let relative_humidity_2m: Int?
        let weather_code: Int
    }
    struct Daily: Decodable {
        let time: [String]
        let weather_code: [Int]
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
        let precipitation_probability_max: [Int?]?
    }
    let current: Current
    let daily: Daily
}

/// v1-290 月曆頂部天氣溫度:用上次天氣頁定位(冇就香港),
/// 唔喺月曆頁彈定位權限。溫度快取30分鐘,唔次次開App都打網絡。
enum CurrentWeather290 {
    static func cachedTempText() -> String? {
        let d = UserDefaults.standard
        let at = d.double(forKey: "dayday.weather.tempAt290")
        guard at > 0, Date().timeIntervalSince1970 - at < 1800,
              let t = d.object(forKey: "dayday.weather.temp290") as? Double
        else { return nil }
        return String(format: "%.0f°", t)
    }
    // v314 主頁天氣特效用真天氣碼(快取30分鐘)
    static func fetchCode314() async -> Int? {
        let d = UserDefaults.standard
        let at = d.double(forKey: "dayday.weather.codeAt314")
        if at > 0, Date().timeIntervalSince1970 - at < 1800,
           let c = d.object(forKey: "dayday.weather.code314") as? Int {
            return c
        }
        var lat = 22.3118, lon = 114.1700
        if let la = d.object(forKey: "dayday.weather.lat290") as? Double,
           let lo = d.object(forKey: "dayday.weather.lon290") as? Double {
            lat = la; lon = lo
        }
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=weather_code&timezone=Asia%2FHong_Kong"
        struct Resp: Decodable {
            struct Cur: Decodable { let weather_code: Int }
            let current: Cur
        }
        guard let url = URL(string: urlStr),
              let (raw, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(Resp.self, from: raw)
        else { return d.object(forKey: "dayday.weather.code314") as? Int }
        d.set(decoded.current.weather_code, forKey: "dayday.weather.code314")
        d.set(Date().timeIntervalSince1970, forKey: "dayday.weather.codeAt314")
        return decoded.current.weather_code
    }
    // v315 一次過拎天氣碼+溫度(熱熔≥33/結冰≤8/落雨加雪要用溫度)
    static func fetchWeather315() async -> (code: Int?, temp: Double?) {
        let d = UserDefaults.standard
        let at = d.double(forKey: "dayday.weather.codeAt314")
        if at > 0, Date().timeIntervalSince1970 - at < 1800,
           let c = d.object(forKey: "dayday.weather.code314") as? Int {
            return (c, d.object(forKey: "dayday.weather.temp290") as? Double)
        }
        var lat = 22.3118, lon = 114.1700
        if let la = d.object(forKey: "dayday.weather.lat290") as? Double,
           let lo = d.object(forKey: "dayday.weather.lon290") as? Double {
            lat = la; lon = lo
        }
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=weather_code,temperature_2m&timezone=Asia%2FHong_Kong"
        struct Resp: Decodable {
            struct Cur: Decodable { let weather_code: Int; let temperature_2m: Double }
            let current: Cur
        }
        guard let url = URL(string: urlStr),
              let (raw, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(Resp.self, from: raw)
        else {
            return (d.object(forKey: "dayday.weather.code314") as? Int,
                    d.object(forKey: "dayday.weather.temp290") as? Double)
        }
        d.set(decoded.current.weather_code, forKey: "dayday.weather.code314")
        d.set(decoded.current.temperature_2m, forKey: "dayday.weather.temp290")
        d.set(Date().timeIntervalSince1970, forKey: "dayday.weather.codeAt314")
        d.set(Date().timeIntervalSince1970, forKey: "dayday.weather.tempAt290")
        return (decoded.current.weather_code, decoded.current.temperature_2m)
    }
    static func fetchTempText() async -> String? {
        if let cached = cachedTempText() { return cached }
        let d = UserDefaults.standard
        var lat = 22.3118, lon = 114.1700
        if let la = d.object(forKey: "dayday.weather.lat290") as? Double,
           let lo = d.object(forKey: "dayday.weather.lon290") as? Double {
            lat = la; lon = lo
        }
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=temperature_2m&timezone=Asia%2FHong_Kong"
        struct Resp: Decodable {
            struct Cur: Decodable { let temperature_2m: Double }
            let current: Cur
        }
        guard let url = URL(string: urlStr),
              let (raw, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(Resp.self, from: raw)
        else { return nil }
        d.set(decoded.current.temperature_2m, forKey: "dayday.weather.temp290")
        d.set(Date().timeIntervalSince1970, forKey: "dayday.weather.tempAt290")
        return String(format: "%.0f°", decoded.current.temperature_2m)
    }
}

func weatherDesc(_ code: Int) -> (String, String) {
    switch code {
    case 0: return ("☀️", "天晴")
    case 1: return ("🌤️", "大致天晴")
    case 2: return ("⛅", "多雲")
    case 3: return ("☁️", "密雲")
    case 45, 48: return ("🌫️", "有霧")
    case 51, 53, 55, 56, 57: return ("🌦️", "毛毛雨")
    case 61, 63, 65, 66, 67, 80, 81, 82: return ("🌧️", "落雨")
    case 71, 73, 75, 77, 85, 86: return ("❄️", "落雪")
    case 95, 96, 99: return ("⛈️", "雷暴")
    default: return ("🌡️", "天氣")
    }
}

final class LocationHelper: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coordinate: CLLocationCoordinate2D? = nil
    private let manager = CLLocationManager()
    override init() {
        super.init()
        // v297: CLLocationManager delegate 只可以喺 main actor 設定，
        // LocationHelper 係由 SwiftUI @StateObject 喺主線程建立。
        MainActor.assumeIsolated {
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
        }
    }
    func request() {
        MainActor.assumeIsolated {
            manager.requestWhenInUseAuthorization()
            manager.requestLocation()
        }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        coordinate = locations.last?.coordinate
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

struct WeatherView: View {
    @EnvironmentObject var store: Store
    @StateObject private var location = LocationHelper()
    @State private var weather: WeatherResponse? = nil
    @State private var placeName: String = ""
    @State private var loading = false
    @State private var showForecast = false
    // v1-119/126: manual region is session-only. These are plain @State,
    // never written to settings, so relaunching returns to auto location.
    @State private var useAuto = true
    @State private var manualDistrict = "油尖旺"
    @State private var fxPulse = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("📍 自動定位", isOn: $useAuto)
                        .onChange(of: useAuto) { auto in
                            if auto { location.request() }
                            Task { await load() }
                        }
                    if !useAuto {
                        Picker("地區（18區）", selection: $manualDistrict) {
                            ForEach(hkDistricts, id: \.0) { d in Text(d.0).tag(d.0) }
                        }
                        .onChange(of: manualDistrict) { _ in Task { await load() } }
                        Text("手動地區只限今次，閂 App 重開會返自動定位。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    Toggle("🌧️ 天氣特效", isOn: $store.data.settings.weatherEffects)
                    Button("重新整理") { Task { await load() } }
                }
                Section("目前天氣") {
                    if loading { ProgressView() }
                    if let w = weather {
                        let d = weatherDesc(w.current.weather_code)
                        HStack {
                            Text(d.0).font(.largeTitle)
                            // v298 卡底係柔色,字色跟卡底走(深色模式primary係白字,
                            // 落淺柔色卡會白底白字)
                            VStack(alignment: .leading) {
                                Text("\(placeName) \(d.1)").bold()
                                Text(String(format: "%.1f°C", w.current.temperature_2m)).font(.title2)
                                if let h = w.current.relative_humidity_2m {
                                    Text("濕度 \(h)%").font(.caption)
                                        .foregroundColor(Color(hex: store.data.settings.softHex)
                                            .readableTextColor.opacity(0.75))
                                }
                                if let hi = w.daily.temperature_2m_max.first,
                                   let lo = w.daily.temperature_2m_min.first {
                                    Text(String(format: "最高 %.0f° / 最低 %.0f°", hi, lo))
                                        .font(.caption)
                                        .foregroundColor(Color(hex: store.data.settings.softHex)
                                            .readableTextColor.opacity(0.75))
                                }
                            }
                            .foregroundColor(Color(hex: store.data.settings.softHex)
                                .readableTextColor)
                            Spacer()
                        }
                        .padding(10)
                        // 80% translucent card over the soft theme colour (v1-120/126).
                        .background(Color(hex: store.data.settings.softHex).opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .listRowBackground(Color.clear)
                        if store.data.settings.weatherEffects {
                            effectsIndicator(code: w.current.weather_code,
                                             temp: w.current.temperature_2m)
                        }
                    } else if !loading {
                        Text("暫時未有天氣資料").foregroundColor(.secondary)
                    }
                }
                Section {
                    Text("📌 資料來源：Open-Meteo (open-meteo.com)\n天氣預報僅供參考，以香港天文台為準")
                        .font(.subheadline.bold())
                }
            }
            .navigationTitle(store.t("weather"))
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("📅 九天預告") { showForecast = true }
                }
            }
            .sheet(isPresented: $showForecast) { forecastSheet }
            .task { location.request(); await load() }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    fxPulse = true
                }
            }
            .onChange(of: location.coordinate?.latitude) { _ in
                if useAuto { Task { await load() } }
            }
        }
    }

    /// Simple visual weather-effect indicators (rain / snow / heat / ice /
    /// thunder / sun / cloud). Full-screen animated effects like Android
    /// are not ported; this is the honest lightweight equivalent.
    private func effectsIndicator(code: Int, temp: Double) -> some View {
        let fx: (String, String)
        if temp >= 33 {
            fx = ("🥵♨️", "高溫 \(Int(temp.rounded()))°C：熱到熔（特效）")
        } else if temp <= 8 {
            fx = ("🧊❄️", "低溫 \(Int(temp.rounded()))°C：結冰（特效）")
        } else {
            switch code {
            case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
                fx = ("🌧️💧💧💧", "落雨特效")
            case 71, 73, 75, 77, 85, 86:
                fx = ("❄️❄️❄️", "落雪特效")
            case 95, 96, 99:
                fx = ("⛈️⚡⚡", "雷暴特效")
            case 0, 1:
                fx = ("☀️🦋🌱", "晴天特效")
            case 45, 48:
                fx = ("🌫️🌫️", "有霧特效")
            default:
                fx = ("☁️☁️☁️", "多雲特效")
            }
        }
        return HStack {
            Text(fx.0).font(.title3)
                .opacity(fxPulse ? 1 : 0.45)
                .offset(y: fxPulse ? 2 : -2)
            Text(fx.1).font(.caption).foregroundColor(.secondary)
            Spacer()
        }
        .listRowBackground(Color.clear)
    }

    private var forecastSheet: some View {
        NavigationStack {
            ZStack {
                // 80% translucent sheet (v1-120/126).
                Color(.systemBackground).opacity(0.8).ignoresSafeArea()
                List {
                    Section {
                        Text("📌 資料來源：Open-Meteo (open-meteo.com)\n天氣預報僅供參考，以香港天文台為準")
                            .font(.subheadline.bold())
                    }
                    if let w = weather {
                        let count = min(9, w.daily.time.count, w.daily.weather_code.count,
                                        w.daily.temperature_2m_max.count,
                                        w.daily.temperature_2m_min.count)
                        ForEach(0..<count, id: \.self) { i in
                            let d = weatherDesc(w.daily.weather_code[i])
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(i == 0 ? "今日 \(w.daily.time[i])" : w.daily.time[i])
                                        .bold(i == 0)
                                    Text(weekdayText(w.daily.time[i]))
                                        .font(.caption).foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("\(d.0) \(d.1)")
                                Text(String(format: "%.0f° / %.0f°",
                                            w.daily.temperature_2m_max[i],
                                            w.daily.temperature_2m_min[i]))
                                if let probs = w.daily.precipitation_probability_max,
                                   i < probs.count, let p = probs[i] {
                                    Text("💧\(p)%").font(.caption)
                                }
                            }
                            .listRowBackground(i == 0
                                ? Color(hex: store.data.settings.themeHex).opacity(0.15)
                                : Color(.systemBackground).opacity(0.8))
                        }
                    } else {
                        Text("暫時未有未來9日預報資料")
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("未來9天天氣預報")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showForecast = false }
                        .bold().foregroundColor(.red)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func weekdayText(_ key: String) -> String {
        guard let date = Date.fromKey(key) else { return "" }
        let names = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
        return "（\(names[Calendar.hk.component(.weekday, from: date) - 1])）"
    }

    private func load() async {
        loading = true
        defer { loading = false }
        // Default Hong Kong silently when auto location is unavailable.
        var lat = 22.3118, lon = 114.1700
        placeName = "香港"
        if useAuto, let c = location.coordinate {
            lat = c.latitude; lon = c.longitude
            // Nearest of the 18 districts for the label.
            var best = hkDistricts[0]
            var bestDist = Double.greatestFiniteMagnitude
            for d in hkDistricts {
                let dist = (d.1 - lat) * (d.1 - lat) + (d.2 - lon) * (d.2 - lon)
                if dist < bestDist { bestDist = dist; best = d }
            }
            placeName = best.0
        } else if !useAuto, let d = hkDistricts.first(where: { $0.0 == manualDistrict }) {
            lat = d.1; lon = d.2; placeName = d.0
        }
        let urlStr = "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)"
            + "&current=temperature_2m,relative_humidity_2m,weather_code"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
            + "&timezone=Asia%2FHong_Kong&forecast_days=9"
        guard let url = URL(string: urlStr),
              let (raw, _) = try? await URLSession.shared.data(from: url),
              let decoded = try? JSONDecoder().decode(WeatherResponse.self, from: raw)
        else { return }
        weather = decoded
        // v1-290 快取溫度+座標俾月曆頂部顯示現有溫度
        let d290 = UserDefaults.standard
        d290.set(decoded.current.temperature_2m, forKey: "dayday.weather.temp290")
        d290.set(Date().timeIntervalSince1970, forKey: "dayday.weather.tempAt290")
        d290.set(lat, forKey: "dayday.weather.lat290")
        d290.set(lon, forKey: "dayday.weather.lon290")
    }
}
