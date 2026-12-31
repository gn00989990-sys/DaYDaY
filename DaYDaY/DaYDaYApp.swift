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
            // v314 主頁天氣特效(雨/雪/晴),唔阻觸摸
            WeatherFxOverlay314(kind: weatherFxKind314)
                .ignoresSafeArea().allowsHitTesting(false)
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
            Task { weatherCode314 = await CurrentWeather290.fetchCode314() }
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

    private var weatherFxKind314: WeatherFxKind314 {
        switch weatherFxPreview314 {
        case "sunny": return .sunny
        case "rain": return .rain
        case "snow": return .snow
        case "none": return .none
        default: break
        }
        guard store.data.settings.weatherEffects,
              let code = weatherCode314 else { return .none }
        switch code {
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99:
            return .rain
        case 71, 73, 75, 77, 85, 86:
            return .snow
        case 0, 1:
            return .sunny
        default:
            return .none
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

// v314 主頁天氣特效:Canvas粒子,雨線/雪花/晴天光芒,唔阻觸摸。
enum WeatherFxKind314 { case none, sunny, rain, snow }
struct WeatherFxOverlay314: View {
    let kind: WeatherFxKind314
    var body: some View {
        if kind != .none {
            TimelineView(.animation) { timeline in
                Canvas { ctx, size in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    switch kind {
                    case .rain:
                        for i in 0..<90 {
                            let seed = Double(i) * 37.7
                            let x = (seed.truncatingRemainder(dividingBy: 100) / 100)
                                * size.width
                            let speed = 420.0 + Double(i % 5) * 60
                            let y = (t * speed + seed * 13)
                                .truncatingRemainder(dividingBy: size.height + 40) - 20
                            var path = Path()
                            path.move(to: CGPoint(x: x, y: y))
                            path.addLine(to: CGPoint(x: x - 4, y: y + 16))
                            ctx.stroke(path,
                                       with: .color(.blue.opacity(0.45)),
                                       lineWidth: 1.6)
                        }
                    case .snow:
                        for i in 0..<70 {
                            let seed = Double(i) * 53.3
                            let baseX = (seed.truncatingRemainder(dividingBy: 100) / 100)
                                * size.width
                            let x = baseX + sin(t * 0.9 + seed) * 18
                            let speed = 36.0 + Double(i % 4) * 14
                            let y = (t * speed + seed * 7)
                                .truncatingRemainder(dividingBy: size.height + 20) - 10
                            let r = 2.0 + Double(i % 3)
                            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y,
                                                            width: r * 2, height: r * 2)),
                                     with: .color(.white.opacity(0.85)))
                        }
                    case .sunny:
                        let cx = size.width - 64, cy = 96.0
                        for i in 0..<12 {
                            let angle = t * 0.25 + Double(i) * .pi / 6
                            var path = Path()
                            path.move(to: CGPoint(x: cx + cos(angle) * 34,
                                                  y: cy + sin(angle) * 34))
                            path.addLine(to: CGPoint(x: cx + cos(angle) * 52,
                                                     y: cy + sin(angle) * 52))
                            ctx.stroke(path,
                                       with: .color(.orange.opacity(0.55)),
                                       lineWidth: 3)
                        }
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - 28, y: cy - 28,
                                                        width: 56, height: 56)),
                                 with: .color(.yellow.opacity(0.75)))
                        for i in 0..<24 {
                            let seed = Double(i) * 41.9
                            let x = (seed.truncatingRemainder(dividingBy: 100) / 100)
                                * size.width
                            let y = ((seed * 3).truncatingRemainder(dividingBy: 100) / 100)
                                * size.height * 0.6
                            let tw = 0.35 + 0.65 * abs(sin(t * 1.6 + seed))
                            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y,
                                                            width: 4, height: 4)),
                                     with: .color(.yellow.opacity(tw * 0.8)))
                        }
                    case .none:
                        break
                    }
                }
            }
        }
    }
}
