import SwiftUI
import LocalAuthentication
import UIKit

@main
struct DaYDaYApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(Color(hex: store.data.settings.themeHex))
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var scenePhase
    // v1-289 底欄成條刪走(記數/月曆/備忘錄三格都冇):月曆同備忘錄
    // 跟Android喺年月下面切換條度換(CalendarView HomeSwitchBar289),
    // 記數入口保留月曆頂部標籤條嗰粒。呢度淨係記住而家睇緊邊版。
    @State private var showMemo289 = false
    // First launch: language, then UI size / transparency setup, then tabs.
    // Existing users (language already chosen before this version) never
    // set needsUiSetup, so they are not sent through setup again.
    @AppStorage("needsUiSetup") private var needsUiSetup = false
    @AppStorage("uiSetupDone") private var uiSetupDone = false
    // App lock (Face ID / passcode), relock after 10s in background.
    @State private var locked = false
    // v314 天氣特效:預覽(開發者面板)優先,冇預覽跟真天氣碼
    @AppStorage("dayday.weatherFxPreview314") private var weatherFxPreview314 = ""
    @State private var weatherCode314: Int? = nil
    @State private var weatherTemp315: Double? = nil // v315
    @State private var backgroundAt: Date? = nil
    @State private var authenticating = false

    var body: some View {
        // v1-276 修走位/撐出框:刪成版scaleEffect放大(v272跟闊度縮放
        // 大屏>1倍成個UI撐出電話框,資料走晒位)。UI唔再縮放,
        // 闊度填滿安全區,大屏最多560置中。背景相用GeometryReader
        // 鎖死畫面大細+clipped,唔俾原圖尺寸撐大版面。
        ZStack {
            Color(hex: store.data.settings.backgroundHex)
                .opacity(store.data.settings.homeAlpha)
                .ignoresSafeArea()
            if let url = store.backgroundImageURL,
               let img = UIImage(contentsOfFile: url.path) {
                GeometryReader { geo in
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .opacity(store.data.settings.backgroundImageAlpha)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
            Group {
                if !store.data.settings.languageChosen {
                    LanguageSelectionView()
                } else if needsUiSetup && !uiSetupDone {
                    UiSetupView()
                } else {
                    mainPages289
                }
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // v314 主頁天氣特效;v319 結冰要摸中熔走,overlay 自己
            // 控制邊啲位食觸摸(其他效果入面 allowsHitTesting(false))
            WeatherFxOverlay314(kind: weatherFxKind314, snow315: weatherSnow315)
                .ignoresSafeArea()
            if locked && store.data.settings.appLockEnabled {
                lockScreen
            }
            // v300 測試模式長期橫額(殺app再入都喺度,頂部唔遮教學掣)
            if Sim300.isActive {
                SimBanner300()
                    .zIndex(50)
            }
        }
        .foregroundColor(store.data.settings.fluorescentEnabled
            ? Color(hex: store.data.settings.fluorescentHex) : nil)
        .onAppear {
            KeyboardDismiss314.shared.install() // v314 撳空白閂鍵盤(全app)
            Task { let w = await CurrentWeather290.fetchWeather315()
                   weatherCode314 = w.code; weatherTemp315 = w.temp }
            AdsManager.shared.startIfConfigured() // v315 真廣告(ID齊先啟動)
            // v299 新手教學：舊用戶（已揀語言）當全部睇咗唔彈返晒，
            // 新安裝（未揀語言）唔標記，之後逐個首次觸發
            TutorialStore299.checkExistingUser299(
                languageChosen: store.data.settings.languageChosen)
            store.scheduleShiftAlarms()   // v294 開App重排班次鬧鐘（未設定就唔彈權限）
            if store.data.settings.appLockEnabled && !locked {
                locked = true
                authenticate()
            }
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                backgroundAt = Date()
            case .active:
                if store.data.settings.appLockEnabled, let since = backgroundAt,
                   Date().timeIntervalSince(since) >= 10 {
                    locked = true
                    authenticate()
                }
                backgroundAt = nil
            default:
                break
            }
        }
    }

    // v1-289 冇底欄:月曆/備忘錄兩版疊住,用hidden切換,
    // 兩邊狀態(睇緊邊個月/篩選)切換完都唔會重置,
    // 底唔留黑位,城鎮overlay亦唔會俾底欄阻住。
    // 記數由月曆頂部標籤條入(NavigationLink),唔再係獨立一版。
    private var mainPages289: some View {
        ZStack {
            CalendarView(showMemo289: $showMemo289)
                .hidden289(showMemo289)
            MemoView(showMemo289: $showMemo289)
                .hidden289(!showMemo289)
        }
    }

    // v315 跟Android weatherFxMode優先次序:雷暴>毛毛雨>有雨/大雨>
    // 低溫結冰(≤8)>高溫熱熔(≥33)>晴>多雲霧;落雨+≤8加雪
    private var weatherSnow315: Bool {
        if weatherFxPreview314 == "snow" { return false }
        guard weatherFxPreview314.isEmpty,
              let t = weatherTemp315, t <= 8 else { return false }
        switch weatherFxKind314 {
        case .drizzle, .rain, .heavy, .thunder: return true
        default: return false
        }
    }
    private var weatherFxKind314: WeatherFxKind314 {
        switch weatherFxPreview314 {
        case "sunny": return .sunny
        case "drizzle": return .drizzle
        case "rain": return .rain
        case "heavy": return .heavy
        case "thunder": return .thunder
        case "cloudy": return .cloudy
        case "heat": return .heat
        case "freeze": return .freeze
        case "snow": return .snow
        case "none": return .none
        default: break
        }
        guard store.data.settings.weatherEffects,
              let code = weatherCode314 else { return .none }
        switch code {
        case 95, 96, 99: return .thunder
        case 51, 53, 55, 56, 57: return .drizzle
        case 61, 80: return .rain          // 有雨
        case 63, 65, 66, 67, 81, 82: return .heavy // 大雨
        case 71, 73, 75, 77, 85, 86: return .snow
        default: break
        }
        if let t = weatherTemp315, t <= 8 { return .freeze }
        if let t = weatherTemp315, t >= 33 { return .heat }
        switch code {
        case 0, 1: return .sunny
        case 2, 3, 45, 48: return .cloudy
        default: return .none
        }
    }

    private var lockScreen: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("🔒").font(.system(size: 56))
            Text("DaYDaY 已鎖定").font(.title2).bold()
            Text("用 Face ID 或密碼解鎖").foregroundColor(.secondary)
            Button {
                authenticate()
            } label: {
                Text("解鎖").bold().frame(maxWidth: .infinity, minHeight: 48)
            }
            .background(Color.red).foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 32)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private func authenticate() {
        guard !authenticating else { return }
        authenticating = true
        let context = LAContext()
        var error: NSError? = nil
        // deviceOwnerAuthentication = biometrics with passcode fallback.
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication,
                                   localizedReason: "解鎖 DaYDaY") { success, _ in
                DispatchQueue.main.async {
                    authenticating = false
                    if success { locked = false }
                }
            }
        } else {
            // No biometrics/passcode available on this device: do not
            // trap the user outside their own data.
            authenticating = false
            locked = false
        }
    }
}

extension View {
    /// v1-289 條件隱藏:留喺版面入面保住狀態,但唔畫唔俾㩒。
    @ViewBuilder func hidden289(_ isHidden: Bool) -> some View {
        if isHidden { self.hidden() } else { self }
    }
}

/// First-launch language picker (v1-46). No skip/close: choosing applies
/// immediately, persists, then goes to the UI size / transparency step
/// (v1-126) before the home tabs.
struct LanguageSelectionView: View {
    @EnvironmentObject var store: Store
    @AppStorage("needsUiSetup") private var needsUiSetup = false
    @AppStorage("uiSetupDone") private var uiSetupDone = false
    private let options: [(String, String)] = [
        ("yue", "繁體中文（廣東話口語）"),
        ("hant", "繁體中文（書面語）"),
        ("hans", "简体中文"),
        ("en", "English"),
    ]
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("🌐").font(.system(size: 56))
            VStack(spacing: 6) {
                Text("請選擇語言").font(.title2).bold()
                Text("请选择语言").font(.subheadline).foregroundColor(.secondary)
                Text("Please choose your language").font(.subheadline).foregroundColor(.secondary)
            }
            VStack(spacing: 12) {
                ForEach(options, id: \.0) { code, label in
                    Button {
                        // v1-288 新用戶畫面UI預設100%(舊用戶唔經呢版,保留調過嘅值)
                        store.data.settings.uiScale = 1
                        store.data.settings.language = code
                        needsUiSetup = true
                        uiSetupDone = false
                        store.data.settings.languageChosen = true
                    } label: {
                        Text(label)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color(.secondarySystemBackground))
                            .cornerRadius(14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 32)
            Spacer()
        }
    }
}

/// First-launch UI size / home transparency step (Android v1-101/112
/// parity): live preview, then the red finish button enters the tabs.
/// Values persist in settings.uiScale / settings.homeAlpha; completion
/// is the UserDefaults uiSetupDone flag.
struct UiSetupView: View {
    @EnvironmentObject var store: Store
    @AppStorage("needsUiSetup") private var needsUiSetup = false
    @AppStorage("uiSetupDone") private var uiSetupDone = false

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("📐").font(.system(size: 48))
            Text("調較畫面大小").font(.title2).bold()
            // Live preview at the chosen scale / transparency.
            VStack(spacing: 6) {
                Text("DaYDaY 班表月曆").bold()
                Text("預覽文字 Preview 123")
                    .foregroundColor(Color(hex: store.data.settings.softHex)
                        .readableTextColor.opacity(0.75))
            }
            .foregroundColor(Color(hex: store.data.settings.softHex).readableTextColor)
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color(hex: store.data.settings.softHex)
                .opacity(store.data.settings.homeAlpha))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .scaleEffect(CGFloat(store.data.settings.uiScale))
            .padding(.horizontal, 32)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("畫面 UI 大小")
                    Spacer()
                    Text("\(Int((store.data.settings.uiScale * 100).rounded()))%").foregroundColor(.secondary)
                }
                Slider(value: Binding(
                    get: { store.data.settings.uiScale * 100 },
                    set: { store.data.settings.uiScale = $0 / 100 }),
                    in: 80...200, step: 5)
                HStack {
                    Text("主頁半透明")
                    Spacer()
                    Text("\(Int((store.data.settings.homeAlpha * 100).rounded()))%").foregroundColor(.secondary)
                }
                Slider(value: Binding(
                    get: { store.data.settings.homeAlpha * 100 },
                    set: { store.data.settings.homeAlpha = $0 / 100 }),
                    in: 20...100, step: 1)
                Text("之後可以喺設定＞頁面設定再調。")
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding(.horizontal, 32)
            Button {
                uiSetupDone = true
                needsUiSetup = false
            } label: {
                Text("✓ 完成，入主頁").bold()
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .background(Color.red).foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 32)
            Spacer()
        }
    }
}

// v314 撳空白位置閂鍵盤(全app,包括sheet):window手勢,
// 撳輸入框本身唔觸發,撳其他位收鍵盤,唔取消原本觸摸(掣照撳到)。
final class KeyboardDismiss314: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismiss314()
    private var installed = false
    func install() {
        guard !installed else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, !self.installed,
                  let window = UIApplication.shared.connectedScenes
                    .compactMap({ $0 as? UIWindowScene })
                    .flatMap({ $0.windows }).first(where: { $0.isKeyWindow })
            else { return }
            let tap = UITapGestureRecognizer(target: self,
                                             action: #selector(self.dismissKeyboard))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            self.installed = true
        }
    }
    @objc private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil,
            from: nil, for: nil)
    }
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldReceive touch: UITouch) -> Bool {
        var view = touch.view
        while let v = view {
            if v is UITextField || v is UITextView { return false }
            view = v.superview
        }
        return true
    }
}

// v315 主頁天氣特效跟齊Android:毛毛雨42滴慢/有雨62滴/大雨80滴快
// (Android毛毛42速度0.55倍、大雨80滴全速,有雨取中間62/0.8倍),
// 晴太陽+蝴蝶、雷暴閃光+雷電、多雲霧橫越、高溫熱光、結冰冰塊、雪。
enum WeatherFxKind314 {
    case none, sunny, drizzle, rain, heavy, thunder, cloudy, heat, freeze, snow
}
struct WeatherFxOverlay314: View {
    let kind: WeatherFxKind314
    var snow315: Bool = false // 落雨+≤8°C加雪(Android v1-146)
    var body: some View {
        // v319 用戶新規則:禁止用 code 整效果。結冰/熱熔改播
        // ComfyUI 生成嘅 18 幀 sprite sheet,code 只播放同擺位;
        // 舊 drawFreeze315 圓圈十字、drawHeat315 直條橙線已刪。
        if kind == .freeze {
            FreezeFx319()
        } else if kind == .heat {
            HeatFx319()
        } else if kind != .none {
            TimelineView(.animation) { timeline in
                Canvas { ctx, size in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    switch kind {
                    case .drizzle: drawRain315(ctx, size, t, drops: 42, speedMul: 0.55, alpha: 0.33)
                    case .rain: drawRain315(ctx, size, t, drops: 62, speedMul: 0.8, alpha: 0.42)
                    case .heavy: drawRain315(ctx, size, t, drops: 80, speedMul: 1.0, alpha: 0.47)
                    case .thunder:
                        drawRain315(ctx, size, t, drops: 80, speedMul: 1.0, alpha: 0.47)
                        drawThunder315(ctx, size, t)
                    case .snow: drawSnow315(ctx, size, t, drops: 80)
                    case .sunny: drawSunny315(ctx, size, t)
                    case .cloudy: drawCloudy315(ctx, size, t)
                    case .heat, .freeze, .none: break // v319 上面播資產
                    }
                    if snow315 { drawSnow315(ctx, size, t, drops: 62) }
                }
            }
            .allowsHitTesting(false)
        }
    }
    private func drawRain315(_ ctx: GraphicsContext, _ size: CGSize,
                             _ t: Double, drops: Int,
                             speedMul: Double, alpha: Double) {
        for i in 0..<drops {
            let seed = Double(i) * 37.7
            let x = (seed.truncatingRemainder(dividingBy: 100) / 100) * size.width
            let speed = (460.0 + Double(i % 5) * 70) * speedMul
            let y = (t * speed + seed * 13)
                .truncatingRemainder(dividingBy: size.height + 40) - 20
            let len = (14.0 + Double(i % 4) * 4) * (speedMul < 0.7 ? 0.7 : 1)
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x - 4, y: y + len))
            ctx.stroke(path, with: .color(.blue.opacity(alpha)), lineWidth: 1.6)
        }
        // 水花(Android splash:毛毛9/大雨16)
        let splashes = drops <= 42 ? 9 : 16
        for i in 0..<splashes {
            let seed = Double(i) * 61.3
            let x = (seed.truncatingRemainder(dividingBy: 100) / 100) * size.width
            let y = ((seed * 1.7).truncatingRemainder(dividingBy: 85) / 100) * size.height
            let age = (t * 1.4 + seed).truncatingRemainder(dividingBy: 1)
            let r = 3 + age * 9
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.35,
                                              width: r * 2, height: r * 0.7)),
                       with: .color(.blue.opacity(0.35 * (1 - age))), lineWidth: 1.2)
        }
    }
    private func drawSnow315(_ ctx: GraphicsContext, _ size: CGSize,
                             _ t: Double, drops: Int) {
        for i in 0..<drops {
            let seed = Double(i) * 53.3
            let baseX = (seed.truncatingRemainder(dividingBy: 100) / 100) * size.width
            let x = baseX + sin(t * 0.9 + seed) * 18
            let speed = 36.0 + Double(i % 4) * 14
            let y = (t * speed + seed * 7)
                .truncatingRemainder(dividingBy: size.height + 20) - 10
            let r = 2.0 + Double(i % 3)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                     with: .color(.white.opacity(0.85)))
        }
    }
    private func drawThunder315(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        // 每約9秒閃一次:全屏閃光+兩條雷電前後腳(Android)
        let cycle = t.truncatingRemainder(dividingBy: 9)
        if cycle < 0.18 {
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .color(.white.opacity(0.35 * (1 - cycle / 0.18))))
        }
        for bolt in 0..<2 {
            let start = Double(bolt) * 0.9
            guard cycle >= start, cycle < start + 0.45 else { continue }
            let fade = 1 - (cycle - start) / 0.45
            var x = size.width * (bolt == 0 ? 0.3 : 0.68)
            var path = Path(); path.move(to: CGPoint(x: x, y: 0))
            for seg in 1...8 {
                x += sin(Double(seg) * 2.3 + Double(bolt) * 5) * 22
                path.addLine(to: CGPoint(x: x, y: size.height * 0.55 * Double(seg) / 8))
            }
            ctx.stroke(path, with: .color(.yellow.opacity(0.9 * fade)), lineWidth: 3)
        }
    }
    private func drawSunny315(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        let cx = size.width - 64, cy = 96.0
        for i in 0..<12 {
            let angle = t * 0.25 + Double(i) * .pi / 6
            var path = Path()
            path.move(to: CGPoint(x: cx + cos(angle) * 34, y: cy + sin(angle) * 34))
            path.addLine(to: CGPoint(x: cx + cos(angle) * 52, y: cy + sin(angle) * 52))
            ctx.stroke(path, with: .color(.orange.opacity(0.55)), lineWidth: 3)
        }
        ctx.fill(Path(ellipseIn: CGRect(x: cx - 28, y: cy - 28, width: 56, height: 56)),
                 with: .color(.yellow.opacity(0.75)))
        // 蝴蝶5隻(Android FLIES=5)
        let cols: [Color] = [.pink, .yellow, .cyan, .purple, .orange]
        for i in 0..<5 {
            let seed = Double(i) * 1.7
            let x = size.width * (0.18 + 0.15 * Double(i)) + sin(t * 0.7 + seed) * 26
            let y = size.height * (0.25 + 0.11 * Double(i)) + cos(t * 1.1 + seed) * 16
            let flap = 4 + 5 * abs(sin(t * 9 + seed))
            ctx.fill(Path(ellipseIn: CGRect(x: x - flap - 4, y: y - 4,
                                            width: flap + 4, height: 8)),
                     with: .color(cols[i].opacity(0.8)))
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y - 4,
                                            width: flap + 4, height: 8)),
                     with: .color(cols[i].opacity(0.8)))
        }
    }
    private func drawCloudy315(_ ctx: GraphicsContext, _ size: CGSize, _ t: Double) {
        // 兩團雲霧每7秒橫越,第二團遲1.2秒(Android)
        for cloudIdx in 0..<2 {
            let cycle = (t - Double(cloudIdx) * 1.2).truncatingRemainder(dividingBy: 7)
            guard cycle >= 0, cycle < 5 else { continue }
            let prog = cycle / 5
            let dir: Double = cloudIdx == 0 ? 1 : -1
            let cx = dir > 0 ? -120 + prog * (size.width + 240)
                             : size.width + 120 - prog * (size.width + 240)
            let cy = size.height * (cloudIdx == 0 ? 0.32 : 0.55)
            let scale = cloudIdx == 0 ? 1.0 : 0.8
            for j in 0..<5 {
                let ox = Double(j - 2) * 52 * scale
                let oy = sin(Double(j) * 1.9) * 14
                let w = 130 * scale, h = 52 * scale
                ctx.fill(Path(ellipseIn: CGRect(x: cx + ox - w / 2, y: cy + oy - h / 2,
                                                width: w, height: h)),
                         with: .color(.gray.opacity(0.20)))
            }
        }
    }
}

// v319 ComfyUI 天氣資產播放器:sprite sheet 6欄x3行=18幀,
// code 只切幀播放同擺位,唔畫任何效果形狀(用戶新規則)。
private struct SpriteFrame319: View {
    let image: String
    let frame: Int
    let w: CGFloat
    let frameH: CGFloat
    var body: some View {
        Image(image).resizable()
            .frame(width: w * 6, height: frameH * 3)
            .offset(x: -CGFloat(frame % 6) * w,
                    y: -CGFloat(frame / 6) * frameH)
            .frame(width: w, height: frameH, alignment: .topLeading)
            .clipped()
    }
    static func frameIndex319(_ t: Double, seed: Double = 0) -> Int {
        Int((t + seed) / 0.11) % 18 // 跟預覽 GIF 110ms/幀
    }
}

// v319 結冰:ComfyUI 霜層資產,alpha 62%(用戶批),3-5塊隨機位,
// 約3個日期格大,每3-7秒結一塊,摸中即熔走,熔走後10分鐘先再結。
private struct FreezeFx319: View {
    private struct Patch319: Identifiable {
        let id = UUID()
        let x: Double; let y: Double; let scale: Double; let seed: Double
    }
    @State private var patches: [Patch319] = []
    @State private var target = Int.random(in: 3...5)
    @State private var meltCooldownUntil = Date.distantPast
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.clear.allowsHitTesting(false)
                TimelineView(.animation) { tl in
                    let t = tl.date.timeIntervalSinceReferenceDate
                    ForEach(patches) { patch in
                        let w = geo.size.width * 0.43 * patch.scale
                        SpriteFrame319(
                            image: "weather_ice319",
                            frame: SpriteFrame319.frameIndex319(t, seed: patch.seed),
                            w: w, frameH: w)
                            .opacity(0.62)
                            .position(x: geo.size.width * patch.x,
                                      y: geo.size.height * patch.y)
                            .onTapGesture { melt319(patch) }
                    }
                }
            }
        }
        .onAppear { spawn319() } // 第一塊即刻結,唔使等
        .task {
            while !Task.isCancelled {
                let wait = Double.random(in: 3...7)
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                spawn319()
            }
        }
    }
    private func spawn319() {
        guard patches.count < target, Date() >= meltCooldownUntil else { return }
        for _ in 0..<8 { // 隨機位,盡量唔好同現有冰塊重疊
            let x = Double.random(in: 0.20...0.80)
            let y = Double.random(in: 0.16...0.84)
            if patches.allSatisfy({ abs($0.x - x) > 0.28 || abs($0.y - y) > 0.22 }) {
                patches.append(Patch319(x: x, y: y,
                                        scale: Double.random(in: 0.8...1.15),
                                        seed: Double.random(in: 0...2)))
                return
            }
        }
        patches.append(Patch319(x: Double.random(in: 0.2...0.8),
                                y: Double.random(in: 0.16...0.84),
                                scale: 1, seed: 0))
    }
    private func melt319(_ patch: Patch319) {
        patches.removeAll { $0.id == patch.id }
        meltCooldownUntil = Date().addingTimeInterval(600) // 10分鐘
    }
}

// v319 熱熔:ComfyUI 熔蠟資產,alpha 50%(用戶批),全闊頂部 overlay,
// 顯示高度壓到190pt唔遮第一行日期;日期數字熔字用戶批保留。
private struct HeatFx319: View {
    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                SpriteFrame319(
                    image: "weather_heat319",
                    frame: SpriteFrame319.frameIndex319(t),
                    w: geo.size.width,
                    frameH: geo.size.width * 272 / 256)
                    .opacity(0.50)
                    .frame(width: geo.size.width, height: 190, alignment: .top)
                    .clipped()
                    .position(x: geo.size.width / 2, y: 89)
            }
        }
        .allowsHitTesting(false)
    }
}
