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
