import SwiftUI
import PhotosUI
import UIKit
@preconcurrency import Vision
import CoreImage
import CoreVideo

enum HomeMode: String, CaseIterable {
    case today, week, month, year
    var label: String {
        switch self {
        case .today: return "今日"
        case .week: return "今週"
        case .month: return "今月"
        case .year: return "今年"
        }
    }
}

// MARK: - Sharing helpers (share sheet; saving to Photos needs a usage
// description key that lives in Info.plist, so route via the share sheet)
struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
@MainActor
func renderShareImage<V: View>(_ view: V) -> UIImage? {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    return renderer.uiImage
}
/// Downscale imported diary photos so the JSON store stays small
func downscaledJPEG(_ data: Data, maxSide: CGFloat = 1024) -> Data {
    guard let img = UIImage(data: data) else { return data }
    let side = max(img.size.width, img.size.height)
    guard side > maxSide else { return img.jpegData(compressionQuality: 0.8) ?? data }
    let ratio = maxSide / side
    let size = CGSize(width: img.size.width * ratio, height: img.size.height * ratio)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let out = UIGraphicsImageRenderer(size: size, format: format).image { _ in
        img.draw(in: CGRect(origin: .zero, size: size))
    }
    return out.jpegData(compressionQuality: 0.8) ?? data
}

// MARK: - v1-289 備忘/記數背景真跟主頁
// v1-288 衰喺邊:備忘/記數淨係喺VStack加咗homeList288(List底透明),
// 但NavigationStack入面根本冇背景層,佢個實色底遮死ContentView
// 後面張背景相,List底透明露出嚟嘅只係NavigationStack白底,
// 所以實機完全冇跟到。v1-289每版自己喺NavigationStack入面
// 最底放PageBackground289,公式同月曆頁一模一樣(底色+背景相+
// 半透底色洗淡),List透明、行卡半透明,背景圖先真係透到出嚟。
// 用現有API:store.backgroundImageURL + settings.backgroundHex /
// homeAlpha / backgroundImageAlpha,唔靠Models嗰個HomeBackground288。
struct PageBackground289: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let settings = store.data.settings
        ZStack {
            Color(hex: settings.backgroundHex)
            if let url = store.backgroundImageURL,
               let img = UIImage(contentsOfFile: url.path) {
                GeometryReader { geo in
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .opacity(min(max(settings.backgroundImageAlpha, 0), 1))
                }
            }
            Color(hex: settings.backgroundHex).opacity(
                settings.backgroundImageName.isEmpty
                    ? max(0.2, min(settings.homeAlpha, 1))
                    : max(0.05, min(settings.homeAlpha, 1)
                        * (1 - min(max(settings.backgroundImageAlpha, 0), 1))))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
extension View {
    /// v1-289 List/Form底透明露出PageBackground289,行卡半透明。
    /// 要直接加喺List上面,唔好加喺外面個VStack度(v1-288教訓)。
    /// 行底用secondarySystemBackground半透明:淺色模式近白、
    /// 深色模式深灰,字色跟primary兩邊都睇得清。
    func pageList289() -> some View {
        self.scrollContentBackground(.hidden)
            .listRowBackground(Color(.secondarySystemBackground).opacity(0.72))
    }
}

// MARK: - v1-293 立體掣(跟Android:撳落凹入、放手彈返)
// 只做縮放/位移/陰影/光暗,唔郁label本身排版;
// List入面照舊用.borderless,唔用呢個style,保住v292各自反應。
struct Press3D293: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .offset(y: configuration.isPressed ? 2 : 0)
            .brightness(configuration.isPressed ? -0.08 : 0)
            .shadow(color: .black.opacity(configuration.isPressed ? 0.12 : 0.30),
                    radius: configuration.isPressed ? 1 : 3,
                    x: 0, y: configuration.isPressed ? 1 : 3)
            .animation(.spring(response: 0.28, dampingFraction: 0.55),
                       value: configuration.isPressed)
    }
}

// MARK: - v1-289 月曆/備忘錄切換條(跟Android:年月下面,
// 左邊漩渦圖標,月曆藍/備忘錄灰,㩒邊個邊個變藍)
struct HomeSwitchBar289: View {
    @EnvironmentObject var store: Store
    @Binding var showMemo: Bool
    var body: some View {
        // v1-291 紫色漩渦遊戲入口刪走(用戶:iOS唔加遊戲住,入口搬百寶袋2號),
        // 月曆/備忘錄兩粒掣拉闊填滿成行
        HStack(spacing: 8) {
            pill289(title: store.t("calendar"), active: !showMemo) { showMemo = false }
            pill289(title: store.t("memo"), active: showMemo) { showMemo = true }
        }
        .padding(.horizontal, 8)
    }
    private func pill289(title: String, active: Bool,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.bold())
                .frame(maxWidth: .infinity, minHeight: 36)
                .foregroundColor(active ? .white : Color(hex: "#334155"))
                .background(LinearGradient(
                    colors: active ? [Color(hex: "#3B9BD4"), Color(hex: "#1D6FA5")]
                                   : [Color(hex: "#F1F5F9"), Color(hex: "#CBD5E1")],
                    startPoint: .top, endPoint: .bottom))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(Press3D293())
    }
}

/// v1-289 截而家成個畫面(window snapshot),分享截圖用。
/// 呼叫前要等分享選單收埋,唔好截埋個選單入去。
@MainActor
func windowSnapshot289() -> UIImage? {
    let scenes = UIApplication.shared.connectedScenes
        .compactMap { $0 as? UIWindowScene }
    guard let scene = scenes.first(where: { $0.activationState == .foregroundActive })
            ?? scenes.first,
          let window = scene.windows.first(where: { $0.isKeyWindow })
            ?? scene.windows.first else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = window.screen.scale
    format.opaque = true
    return UIGraphicsImageRenderer(size: window.bounds.size, format: format).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
}

/// v1-289 月曆格金額標籤格式(跟Android:-$16 / -$149.40 / -$2,005,
/// 整數唔出分毫,有分先出兩位,千位加逗號)
func dayMoneyLabel289(cents: Int, isIncome: Bool) -> String {
    let v = abs(cents)
    var dollars = "\(v / 100)"
    var grouped = ""
    while dollars.count > 3 {
        grouped = "," + String(dollars.suffix(3)) + grouped
        dollars = String(dollars.dropLast(3))
    }
    grouped = dollars + grouped
    let frac = v % 100
    let body = frac == 0 ? grouped
        : grouped + "." + String(format: "%02d", frac)
    return (isIncome ? "+$" : "-$") + body
}

struct CalendarView: View {
    @EnvironmentObject var store: Store
    // v1-289 月曆/備忘錄切換(DaYDaYApp持有,底欄已刪)
    var showMemo289: Binding<Bool>? = nil
    @State private var mode: HomeMode = .month
    @State private var month: Date = Date().dayStart
    @State private var anchorDay: Date = Date().dayStart
    @State private var year: Int = Calendar.hk.component(.year, from: Date())
    @State private var selectedDay: Date? = nil
    @State private var highlightShift: String? = nil
    @State private var pinchScale: CGFloat = 1
    @State private var didInitMode = false
    @State private var monthSlide285 = 1 // v1-285 月份換頁方向(1下月/-1上月)
    @State private var showSearch = false
    @State private var showSettings286 = false // v1-286 左上角工具箱入設定
    @State private var showVoice = false
    @State private var shareItem: ShareItem? = nil
    @State private var showWeather287 = false // v1-287 天氣搬頂部
    @State private var weatherTemp290: String? = CurrentWeather290.cachedTempText() // v1-290 頂部現有溫度
    @State private var showTown287 = false // v1-287 年曆再縮入城鎮
    @State private var showShareChoice289 = false // v1-289 分享揀班表/截圖
    @State private var isekaiURL289: URL? = nil // v1-289 入城鎮穿越片(播緊先有值)
    // v299 新手教學逐個首次觸發(主頁/語音/標籤/搜尋,唔一次過彈晒)
    @State private var showHomeTut299 = false
    @State private var showVoiceTut299 = false
    @State private var showSearchTut299 = false
    @State private var showTagTut299 = false
    @State private var homeTutShownThisSession299 = false
    // v300 手冊跳頁:主頁/語音/標籤喺主頁出卡,搜尋入搜尋頁出卡
    @State private var manualKind300: TutorialKind299? = nil
    @State private var manualSearch300 = false
    // v303 教學箭咀錨點frame(工具箱/記數/日記/標籤/月曆/語音/搜尋)
    @State private var tutorialFrames303: [String: CGRect] = [:]
    @State private var searchFrames303: [String: CGRect] = [:]

    private var settings: AppSettings { store.data.settings }
    private var ink: Color { store.pageInk295(for: .home) }
    private func fs(_ n: CGFloat) -> CGFloat {
        n * CGFloat(min(max(settings.uiScale, 0.8), 2.0))
    }
    // v1-287 月曆全部掣同一半透明底色膠囊,突顯少少唔搶背景圖,
    // 用自己背景相都睇得到(工具箱/天氣/今月/語音/搜索/分享同一隻色)
    private func capsule287<V: View>(_ content: V) -> some View {
        // v1-293 立體膠囊:上淺下深漸變+頂部高光+底邊陰影,跟Android掣
        content
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(LinearGradient(
                colors: [Color.white.opacity(0.85),
                         Color(hex: settings.softHex).opacity(0.88),
                         Color(hex: settings.softHex).opacity(0.62)],
                startPoint: .top, endPoint: .bottom))
            // v298 膠囊底係白+柔色漸變,字色跟膠囊底走,
            // 唔跟頁面ink(深底頁ink係白字,白字落淺膠囊睇唔到)
            .foregroundColor(Color(hex: settings.softHex).readableTextColor)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.65), lineWidth: 1))
            .shadow(color: .black.opacity(0.25), radius: 2.5, x: 0, y: 2)
    }
    private func gridDays(for monthDate: Date) -> [Date] {
        let cal = Calendar.hk
        let first = cal.date(from: cal.dateComponents([.year, .month], from: monthDate)) ?? monthDate
        let weekday = cal.component(.weekday, from: first) // 1 Sun
        let offset = (weekday - settings.weekStart + 7) % 7
        let start = first.adding(days: -offset)
        return (0..<42).map { start.adding(days: $0) }
    }
    private var weekdayNames: [String] {
        let all = ["日", "一", "二", "三", "四", "五", "六"]
        let s = settings.weekStart - 1
        return (0..<7).map { all[(s + $0) % 7] }
    }
    private var title: String {
        switch mode {
        case .today:
            let c = Calendar.hk.dateComponents([.year, .month, .day], from: anchorDay)
            return "\(c.year ?? 0)年\(c.month ?? 0)月\(c.day ?? 0)日"
        case .week:
            return "今週"
        case .month:
            let c = Calendar.hk.dateComponents([.year, .month], from: month)
            return "\(c.year ?? 0)年\(c.month ?? 0)月"
        case .year:
            return "\(year)年"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 6) {
                header
                // v1-289 年月下面切換條(漩渦+月曆/備忘錄),
                // 喺工具箱/天氣/年月/今月嗰行下面,唔撞位
                if let showMemo289 {
                    HomeSwitchBar289(showMemo: showMemo289)
                }
                legendRow
                // v298 全頁一齊拉:頂欄(年月/工具/切換條/標籤條)固定,
                // 下面月曆+廣告位+本月事務入同一個ScrollView,
                // 手指喺月曆定本月事務上下拉都捲到成版。
                // 年曆本身已有ScrollView,唔再包多層免巢狀捲動打架。
                if mode == .year {
                    yearView
                        .clipped()
                        .scaleEffect(pinchScale)
                        .transition(.opacity)
                        .animation(.easeInOut(duration: 0.25), value: mode)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            Group {
                                switch mode {
                                case .today: todayView
                                case .week: weekView
                                case .month: monthView
                                    // v1-285 月份換頁滑動效果:下月由右入、上月由左入,
                                    // 唔再成頁即刻轉。id跟月份先有入/出轉場。
                                    .id(month)
                                    .transition(.asymmetric(
                                        insertion: .move(edge: monthSlide285 >= 0 ? .trailing : .leading)
                                            .combined(with: .opacity),
                                        removal: .move(edge: monthSlide285 >= 0 ? .leading : .trailing)
                                            .combined(with: .opacity)))
                                case .year: EmptyView()
                                }
                            }
                            .clipped()
                            .scaleEffect(pinchScale)
                            .transition(.opacity)
                            .animation(.easeInOut(duration: 0.32), value: month)
                            .animation(.easeInOut(duration: 0.25), value: mode)
                            if mode == .month { monthAffairs }
                        }
                        .padding(.bottom, 8)
                    }
                }
            }
            .background {
                // v1-285 背景圖層真兇:背景相以前淨放喺 TabView 後面,
                // TabView/NavigationStack 實色底遮死咗,所以揀咗相都冇。
                // 而家背景相直接做月曆頁最底層(內容下面、TabView上面),
                // 上面再加一層半透底色調深淺,格仔照舊透到相。
                ZStack {
                    Color(hex: settings.backgroundHex)
                    if let url = store.backgroundImageURL,
                       let img = UIImage(contentsOfFile: url.path) {
                        GeometryReader { geo in
                            Image(uiImage: img).resizable().scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipped()
                                .opacity(min(max(settings.backgroundImageAlpha, 0), 1))
                        }
                    }
                    Color(hex: settings.backgroundHex).opacity(
                        settings.backgroundImageName.isEmpty
                            ? max(0.2, min(settings.homeAlpha, 1))
                            : max(0.05, min(settings.homeAlpha, 1)
                                * (1 - min(max(settings.backgroundImageAlpha, 0), 1))))
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
            .navigationBarHidden(true)
            // v1-287 年曆再縮:城鎮全版動畫入嚟,放大/返回掣返年曆
            .overlay {
                if showTown287 {
                    TownView(onExit287: {
                        withAnimation(.easeInOut(duration: 0.35)) { showTown287 = false }
                    })
                    .transition(.scale(scale: 0.82).combined(with: .opacity))
                    .zIndex(10)
                }
            }
            // v1-289 入城鎮穿越片:全屏播完先入城鎮,
            // 播唔到/5秒保險由IsekaiVideo289自己收尾叫onFinish
            .overlay {
                if let isekaiURL289 {
                    IsekaiVideo289(url: isekaiURL289) {
                        self.isekaiURL289 = nil
                        withAnimation(.easeInOut(duration: 0.35)) { showTown287 = true }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black)
                    .ignoresSafeArea()
                    .zIndex(20)
                }
            }
            // v299 新手教學浮窗(畫面中間半透明卡,跟Android)
            .overlay { tutorialOverlays299 }
            .onPreferenceChange(TutorialAnchorKey303.self) {
                tutorialFrames303 = $0
            }
            .simultaneousGesture(pinchGesture) // v298 唔好阻住單指上下捲
            .task {
                // v1-290 頂部天氣溫度(快取30分鐘,冇網就淨圖示)
                if let t = await CurrentWeather290.fetchTempText() {
                    weatherTemp290 = t
                }
            }
            .onAppear {
                if !didInitMode {
                    didInitMode = true
                    mode = HomeMode(rawValue: settings.defaultHomeMode) ?? .month
                }
                checkTutorials299()
            }
            .onChange(of: showSettings286) { open in
                // v299 set完排班閂設定返主頁,先彈標籤教學
                // v300 手冊跳頁優先:閂設定返主頁出嗰套教學
                if !open {
                    if !checkManual300() { checkTutorials299() }
                }
            }
            .sheet(item: Binding(get: { selectedDay.map { DayID(date: $0) } },
                                  set: { selectedDay = $0?.date })) { item in
                DayView(date: item.date)
            }
            .sheet(isPresented: $showSearch) {
                ZStack {
                    SearchView { day in selectedDay = day }
                    // v300 手冊搜尋教學:入到搜尋頁先出卡+箭咀指搜尋欄
                    if manualSearch300 {
                        TutorialCard299(kind: .search, primaryTitle: "完成",
                                        allowSkip: true,
                                        onFinish: { _ in finishManualSearch300() },
                                        onSkip: { finishManualSearch300() },
                                        frames303: searchFrames303)
                            .zIndex(30)
                    }
                }
                .onPreferenceChange(TutorialAnchorKey303.self) {
                    searchFrames303 = $0
                }
            }
            .sheet(isPresented: $showVoice) { VoiceAddView() }
            .sheet(isPresented: $showSettings286) {
                SettingsView().environmentObject(store)
            }
            .sheet(isPresented: $showWeather287) {
                WeatherView().environmentObject(store)
            }
            .sheet(item: $shareItem) { item in ShareSheet(items: [item.image]) }
            // v1-289 分享加返截圖:揀班表(更表卡)或者截圖(而家月曆畫面)
            .confirmationDialog("分享", isPresented: $showShareChoice289,
                                titleVisibility: .visible) {
                Button("分享班表") {
                    if let img = renderShareImage(
                        RosterShareCard(month: month).environmentObject(store)) {
                        shareItem = ShareItem(image: img)
                    }
                }
                Button("分享截圖") { captureScreenshot289() }
                Button("取消", role: .cancel) {}
            }
        }
    }

    // v299 新手教學:逐個首次觸發,邊個時機啱先彈邊個
    @ViewBuilder private var tutorialOverlays299: some View {
        if let kind = manualKind300 {
            // v300 手冊重溫:喺嗰頁上面出卡,睇完返手冊揀單
            TutorialCard299(kind: kind, primaryTitle: "完成",
                            allowSkip: true,
                            onFinish: { _ in finishManual300() },
                            onSkip: { finishManual300() },
                            frames303: tutorialFrames303)
            .zIndex(30)
        } else if showHomeTut299 {
            TutorialCard299(kind: .home, primaryTitle: "開始使用",
                            showDontShow: true,
                            onFinish: { dontShow in
                showHomeTut299 = false
                if dontShow { TutorialStore299.markSeen(.home) }
                // 跟Android:撳「開始使用」後30秒先彈語音教學
                TutorialStore299.scheduleVoice299()
                DispatchQueue.main.asyncAfter(deadline: .now() + 31) {
                    checkTutorials299()
                }
                            }, frames303: tutorialFrames303)
            .zIndex(30)
        } else if showTagTut299 {
            TutorialCard299(kind: .tag, primaryTitle: "知道，去撳標籤",
                            allowSkip: true,
                            onFinish: { _ in showTagTut299 = false },
                            onSkip: {
                                showTagTut299 = false
                                TutorialStore299.tagPending299 = false
                                TutorialStore299.markSeen(.tag)
                            },
                            frames303: tutorialFrames303)
            .zIndex(30)
        } else if showVoiceTut299 {
            TutorialCard299(kind: .voice, primaryTitle: "去試語音",
                            allowSkip: true,
                            onFinish: { _ in
                                showVoiceTut299 = false
                                TutorialStore299.markSeen(.voice)
                                TutorialStore299.clearVoiceDue299()
                                showVoice = true
                            },
                            onSkip: {
                                showVoiceTut299 = false
                                TutorialStore299.markSeen(.voice)
                                TutorialStore299.clearVoiceDue299()
                            },
                            frames303: tutorialFrames303)
            .zIndex(30)
        } else if showSearchTut299 {
            TutorialCard299(kind: .search, primaryTitle: "開始搜尋",
                            allowSkip: true,
                            onFinish: { _ in
                                showSearchTut299 = false
                                TutorialStore299.markSeen(.search)
                                showSearch = true
                            },
                            onSkip: {
                                showSearchTut299 = false
                                TutorialStore299.markSeen(.search)
                                showSearch = true
                            },
                            frames303: tutorialFrames303)
            .zIndex(30)
        }
    }

    // v300 手冊跳頁接收:有pending先處理,回傳有冇處理
    private func checkManual300() -> Bool {
        guard let kind = ManualTut300.pending else { return false }
        ManualTut300.pending = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            switch kind {
            case .search:
                manualSearch300 = true
                showSearch = true
            case .home, .voice, .tag:
                if kind == .tag { mode = .month }
                manualKind300 = kind
            default:
                break
            }
        }
        return true
    }
    private func finishManual300() {
        manualKind300 = nil
        returnToManual300()
    }
    private func finishManualSearch300() {
        manualSearch300 = false
        showSearch = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            returnToManual300()
        }
    }
    private func returnToManual300() {
        // 睇完返手冊揀單:開返設定,設定嗰邊自動入返手冊頁
        ManualTut300.returnToManual = true
        showSettings286 = true
    }

    private func checkTutorials299() {
        // 有其他版面/sheet開緊唔疊住彈,等返主頁先
        guard !showTown287, isekaiURL289 == nil, !showSettings286,
              !showSearch, !showVoice, selectedDay == nil,
              !showHomeTut299, !showTagTut299, !showVoiceTut299,
              !showSearchTut299, manualKind300 == nil,
              !manualSearch300 else { return }
        if !TutorialStore299.isSeen(.home)
            && !homeTutShownThisSession299 {
            homeTutShownThisSession299 = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                if !showSettings286 && !showTown287 {
                    showHomeTut299 = true
                } else {
                    homeTutShownThisSession299 = false
                }
            }
            return
        }
        if TutorialStore299.tagPending299
            && !TutorialStore299.isSeen(.tag) && settings.shiftEnabled {
            showTagTut299 = true
            return
        }
        if !TutorialStore299.isSeen(.voice),
           let due = TutorialStore299.voiceDue299, Date() >= due {
            showVoiceTut299 = true
        }
    }

    // v1-47 pinch: spread >1.25 zoom in a level, pinch <0.80 zoom out a level
    // v1-291 靈敏度可調(設定>假期下面>多語言上面滑桿,0.5...2.0,預設1=舊觸感):
    // 靈敏度愈高,門檻愈近1(輕輕縮就轉),跟手放大縮細幅度都放大;
    // 愈低要縮得愈多先轉,唔易誤觸。門檻同視覺跟手一齊縮放,觸感一致。
    private var pinchGesture: some Gesture {
        let sens291 = min(max(settings.pinchSensitivity291, 0.5), 2.0)
        return MagnificationGesture()
            .onChanged { v in
                pinchScale = min(1.20, max(0.80, 1 + (v - 1) * sens291))
            }
            .onEnded { v in
                // v300 疾一下真兇:以前鬆手即刻pinchScale=1一幀跳返,
                // 同一刻又切mode重建版面,兩下跳疊埋。依家縮放比例
                // 同mode切換入同一個動畫連住手指過渡返1,唔跳位。
                if v > 1 + 0.25 / sens291 {
                    withAnimation(.easeInOut(duration: 0.30)) {
                        pinchScale = 1
                        zoomIn300()
                    }
                } else if v < 1 - 0.20 / sens291 {
                    withAnimation(.easeInOut(duration: 0.30)) {
                        pinchScale = 1
                        zoomOut300()
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.22)) {
                        pinchScale = 1
                    }
                }
            }
    }
    // v1-289 分享截圖:等選單收埋先截window,唔好截埋選單;
    // 截唔到就用ImageRenderer重畫月曆版面頂上,唔好㩒完冇反應
    private func captureScreenshot289() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            Task { @MainActor in
            if let img = windowSnapshot289() {
                shareItem = ShareItem(image: img)
            } else if let img = renderShareImage(
                ZStack {
                    PageBackground289()
                    VStack(spacing: 6) {
                        header
                        if let showMemo289 {
                            HomeSwitchBar289(showMemo: showMemo289)
                        }
                        legendRow
                        monthView
                        if mode == .month {
                            monthAffairs.frame(maxHeight: 230).clipped()
                        }
                    }
                    .padding(.vertical, 8)
                }
                .frame(width: 390, height: 760)
                .environmentObject(store)) {
                shareItem = ShareItem(image: img)
            }
            }
        }
    }
    // v1-289 年曆再縮入城鎮:隨機揀一條穿越片全屏播,
    // bundle搵唔到片就直接入城鎮,唔卡死
    private func enterTown289() {
        let names = ["isekai_a", "isekai_b", "isekai_c"].shuffled()
        if let url = names.compactMap({
            Bundle.main.url(forResource: $0, withExtension: "mp4")
        }).first {
            isekaiURL289 = url
        } else {
            showTown287 = true
        }
    }
    private func zoomIn300() {
        // v1-289 城鎮/穿越片開緊嗰陣,底層月曆唔好再食縮放手勢
        // v300 動畫由pinch onEnded嗰邊包住,同pinchScale一齊過渡
        guard !showTown287, isekaiURL289 == nil else { return }
        switch mode {
            case .year:
                month = Calendar.hk.date(from: DateComponents(year: year, month: Calendar.hk.component(.month, from: Date()))) ?? month
                mode = .month
            case .month, .week:
                anchorDay = Date().dayStart
                mode = .today
        case .today: break
        }
    }
    private func zoomOut300() {
        guard !showTown287, isekaiURL289 == nil else { return }
        switch mode {
            case .today, .week:
                month = anchorDay
                mode = .month
            case .month:
                year = Calendar.hk.component(.year, from: month)
                mode = .year
            case .year:
                // v1-290 iOS唔加遊戲住(用戶決定,月曆版上架):
                // 年曆再縮唔入城鎮。城鎮code/穿越片留低唔刪,
            // 將來加返只要接返enterTown289()呢一行。
            break
        }
    }

    // v1-290 頂欄分件:細UI一行,大UI(>=105%,140%實測疊住,加溫度後110%都逼)
    // 分兩行——第一行年月+今月,第二行工具箱+天氣溫度,
    // 唔再ZStack置中標題壓住兩邊掣。
    private var toolboxButton290: some View {
        Button { showSettings286 = true } label: {
            capsule287(Text("🧰").font(.system(size: fs(15))))
        }
        .buttonStyle(Press3D293())
        .accessibilityLabel(store.t("settings"))
        .tutorialAnchor303("toolbox")
    }
    private var weatherButton290: some View {
        Button { showWeather287 = true } label: {
            capsule287(Text(weatherTemp290.map { "🌤️ \($0)" } ?? "🌤️")
                .font(.system(size: fs(15), weight: .semibold))
                .lineLimit(1).fixedSize())
        }
        .buttonStyle(Press3D293())
        .accessibilityLabel(store.t("weather"))
    }
    private var titleRow290: some View {
        HStack(spacing: 4) {
            Button { step(-1) } label: {
                capsule287(Image(systemName: "chevron.left")
                    .font(.system(size: fs(13), weight: .bold)))
            }
            .buttonStyle(Press3D293())
            Text(title).font(.system(size: fs(20), weight: .bold))
                .foregroundColor(ink).lineLimit(1).fixedSize()
            Button { step(1) } label: {
                capsule287(Image(systemName: "chevron.right")
                    .font(.system(size: fs(13), weight: .bold)))
            }
            .buttonStyle(Press3D293())
        }
    }
    private var modeMenu290: some View {
        HStack(spacing: 6) {
            if mode != .today && mode != .month {
                Button { goCurrent() } label: {
                    capsule287(Text("↩").font(.caption.bold()))
                }
                .buttonStyle(Press3D293())
            }
            Menu {
                ForEach(HomeMode.allCases, id: \.self) { m in
                    Button(m.label) { withAnimation { mode = m } }
                }
            } label: {
                capsule287(Text(mode.label).font(.subheadline.bold())
                    .lineLimit(1).fixedSize())
            }
            .buttonStyle(Press3D293())
        }
    }
    private var header: some View {
        Group {
            if settings.uiScale >= 1.05 {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        titleRow290
                        Spacer(minLength: 0)
                        modeMenu290
                    }
                    HStack(spacing: 6) {
                        toolboxButton290
                        weatherButton290
                        Spacer(minLength: 0)
                    }
                }
            } else {
                HStack(spacing: 6) {
                    toolboxButton290
                    weatherButton290
                    Spacer(minLength: 0)
                    titleRow290
                    Spacer(minLength: 0)
                    modeMenu290
                }
            }
        }
        .padding(.horizontal, 8)
    }
    private func step(_ n: Int) {
        // v1-285 換頁有滑動效果(月份最明顯,其他模式跟方向淡入)
        monthSlide285 = n
        withAnimation(.easeInOut(duration: 0.32)) {
            switch mode {
            case .today: anchorDay = anchorDay.adding(days: n)
            case .week: anchorDay = anchorDay.adding(days: 7 * n)
            case .month: month = month.adding(months: n)
            case .year: year += n
            }
        }
    }
    private func goCurrent() {
        anchorDay = Date().dayStart
        month = Date().dayStart
        year = Calendar.hk.component(.year, from: Date())
    }

    private var legendRow: some View {
        // v1-287:A/P/N/O標籤左邊可左右滑,記數/日記/紀念日右邊固定,
        // 成條有底色,啲掣唔自動走位穿出去,紀念日唔俾切走。
        // 「排班顯示」收咗入排班設定頁最底,頂部唔再顯示。
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if settings.shiftEnabled {
                        ForEach(store.allShiftNames, id: \.self) { name in
                            // v1-293 班次chip立體掣:漸變+高光,撳落凹彈
                            Button {
                                highlightShift = (highlightShift == name ? nil : name)
                                // v299 標籤教學:撳一次標籤先算完成
                                // v303 遮罩穿透後卡喺度都撳到標籤,
                                // 撳完自動收卡(首次+手冊重溫都係)
                                if manualKind300 == .tag {
                                    TutorialStore299.markSeen(.tag)
                                    finishManual300()
                                } else if showTagTut299
                                    || TutorialStore299.tagPending299 {
                                    TutorialStore299.tagPending299 = false
                                    TutorialStore299.markSeen(.tag)
                                    showTagTut299 = false
                                }
                            } label: {
                                Text(store.shiftLabel(name))
                                    .font(.system(size: fs(12), weight: .bold))
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(LinearGradient(
                                        colors: [store.shiftColor(name).opacity(highlightShift == name ? 1 : 0.45),
                                                 store.shiftColor(name).opacity(highlightShift == name ? 0.75 : 0.22)],
                                        startPoint: .top, endPoint: .bottom))
                                    .foregroundColor(highlightShift == name ? store.textColor(on: store.shiftColor(name)) : ink)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.55), lineWidth: 1))
                            }
                            .buttonStyle(Press3D293())
                        }
                    }
                }
                .padding(.leading, 4)
            }
            .tutorialAnchor303("shiftTags")
            .frame(maxWidth: .infinity)
            HStack(spacing: 4) {
                NavigationLink { MoneyView() } label: {
                    capsule287(Text("🧮 \(store.t("money"))").font(.system(size: fs(12), weight: .bold)).lineLimit(1).fixedSize())
                }
                .buttonStyle(Press3D293())
                .tutorialAnchor303("moneyTab")
                NavigationLink { DiaryView(date: Date().dayStart) } label: {
                    capsule287(Text("📓 \(store.t("diary"))").font(.system(size: fs(12), weight: .bold)).lineLimit(1).fixedSize())
                }
                .buttonStyle(Press3D293())
                .tutorialAnchor303("diaryTab")
                NavigationLink { AnniversaryListView() } label: {
                    capsule287(Text("🎂 \(store.t("anniversary"))").font(.system(size: fs(12), weight: .bold)).lineLimit(1).fixedSize())
                }
                .buttonStyle(Press3D293())
            }
            .fixedSize()
        }
        .padding(.horizontal, 6).padding(.vertical, 5)
        .background(Color(hex: settings.softHex).opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal, 8)
    }

    private var weekdayHeader: some View {
        HStack(spacing: 2) {
            ForEach(weekdayNames, id: \.self) { w in
                Text(w).font(.system(size: fs(12), weight: .bold)).frame(maxWidth: .infinity)
                    .foregroundColor(w == "日" ? .red : (w == "六" ? .blue : ink))
            }
        }
        .padding(.horizontal, 4)
    }

    // v1-293 跨日橫條(跟Android):跨日事項唔再逐格chip,
    // 喺嗰行拉一條橫條跨實際日子,跨週自動斷開續落下一行,
    // 兩端用◀▶標示仲有續。色跟事項類別(代辦綠/重要紅/一般主題色,
    // 事項本身冇自訂色欄位)。每行最多2條lane,多出嚟嘅以+N標示,
    // 撳入嗰日睇得返全部,唔會唔見咗。
    struct Span293: Identifiable {
        let id: String
        let event: CalEvent
        let startCol: Int
        let endCol: Int
        let lane: Int
        let before: Bool
        let after: Bool
    }
    private func spanBars293(week: [Date]) -> (bars: [Span293], overflow: Int) {
        var segs: [(CalEvent, Int, Int, Bool, Bool)] = []
        for e in store.data.events where e.durationDays > 0 {
            var col = 0
            while col < 7 {
                if e.occurs(on: week[col]) {
                    var end = col
                    while end + 1 < 7 && e.occurs(on: week[end + 1]) { end += 1 }
                    let before = e.occurs(on: week[col].adding(days: -1))
                    let after = e.occurs(on: week[end].adding(days: 1))
                    segs.append((e, col, end, before, after))
                    col = end + 1
                } else { col += 1 }
            }
        }
        segs.sort { $0.1 != $1.1 ? $0.1 < $1.1 : $0.2 > $1.2 }
        var laneEnd = [-1, -1]
        var bars: [Span293] = []
        var overflow = 0
        for seg in segs {
            if let lane = laneEnd.firstIndex(where: { $0 < seg.1 }) {
                laneEnd[lane] = seg.2
                bars.append(Span293(id: "\(seg.0.id)-\(seg.1)", event: seg.0,
                                    startCol: seg.1, endCol: seg.2, lane: lane,
                                    before: seg.3, after: seg.4))
            } else { overflow += 1 }
        }
        return (bars, overflow)
    }
    private func spanColor293(_ e: CalEvent) -> Color {
        switch e.kind {
        case .todo: return Color(hex: "#2F9E44")
        case .important: return Color(hex: "#D64545")
        case .normal: return Color(hex: settings.themeHex)
        }
    }
    private func weekRow293(days: [Date], monthRef: Date?) -> some View {
        let (bars, overflow) = spanBars293(week: days)
        return ZStack(alignment: .topLeading) {
            HStack(spacing: 2) {
                ForEach(days, id: \.self) { day in
                    DayCell(day: day,
                            inMonth: monthRef == nil || Calendar.hk.component(.month, from: day) == Calendar.hk.component(.month, from: monthRef!),
                            highlightShift: highlightShift, hideSpan293: true)
                        .frame(maxWidth: .infinity)
                        .onTapGesture { selectedDay = day }
                }
            }
            GeometryReader { geo in
                let cellW = (geo.size.width - 12) / 7
                ForEach(bars) { bar in
                    let w = CGFloat(bar.endCol - bar.startCol + 1) * cellW
                        + CGFloat(bar.endCol - bar.startCol) * 2
                    Text((bar.before ? "◀" : "☐") + bar.event.iconDisplay + bar.event.title + (bar.after ? " ▶" : ""))
                        .font(.system(size: fs(8.5), weight: .bold))
                        .strikethrough(bar.event.kind == .todo && bar.event.done)
                        .lineLimit(1)
                        .foregroundColor(spanColor293(bar.event).readableTextColor)
                        .padding(.horizontal, 4)
                        .frame(width: w, height: 13, alignment: .leading)
                        .background(LinearGradient(
                            colors: [spanColor293(bar.event).opacity(0.95),
                                     spanColor293(bar.event).opacity(0.75)],
                            startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                        .opacity(bar.event.kind == .todo && bar.event.done ? 0.55 : 0.92)
                        .offset(x: CGFloat(bar.startCol) * (cellW + 2),
                                y: 43 + CGFloat(bar.lane) * 14)
                        .onTapGesture { selectedDay = days[bar.startCol] }
                }
                if overflow > 0 {
                    Text("+\(overflow)")
                        .font(.system(size: fs(8), weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 3)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Capsule())
                        .offset(x: geo.size.width - 24, y: 43)
                }
            }
            .frame(height: 74)
        }
    }

    private var monthView: some View {
        VStack(spacing: 2) {
            weekdayHeader
            VStack(spacing: 2) {
                ForEach(0..<6, id: \.self) { row in
                    weekRow293(days: Array(gridDays(for: month)[row * 7..<(row + 1) * 7]),
                               monthRef: month)
                }
            }
            .padding(.horizontal, 4)
        }
        .tutorialAnchor303("calendarGrid")
        // v298 simultaneous+方向檢查:上下拉俾ScrollView捲頁,
        // 橫向明顯大過直向先當左右掃換月,唔打架
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) else { return }
            // v1-285 左右掃換月都行滑動轉場,同箭嘴一致
            if v.translation.width < -40 { step(1) }
            else if v.translation.width > 40 { step(-1) }
        })
    }

    // v1-47 year: 12 mini months, tap to enter month
    private var yearView: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(1...12, id: \.self) { m in
                    miniMonth(m)
                }
            }
            .padding(.horizontal, 8)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) else { return }
            if v.translation.width < -40 { year += 1 }
            else if v.translation.width > 40 { year -= 1 }
        })
    }
    private func miniMonth(_ m: Int) -> some View {
        let monthDate = Calendar.hk.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
        let isCurrent = year == Calendar.hk.component(.year, from: Date())
            && m == Calendar.hk.component(.month, from: Date())
        return VStack(spacing: 2) {
            Text("\(m)月").font(.caption.bold())
                .foregroundColor(isCurrent ? Color(hex: settings.themeHex) : ink)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: 7), spacing: 1) {
                ForEach(gridDays(for: monthDate), id: \.self) { day in
                    let inMonth = Calendar.hk.component(.month, from: day) == m
                    let isToday = day.key == Date().key
                    Text(inMonth ? "\(Calendar.hk.component(.day, from: day))" : "")
                        .font(.system(size: 8, weight: isToday ? .bold : .regular))
                        .foregroundColor(isToday ? .red : ink)
                        .frame(maxWidth: .infinity)
                        .background(cellTint(day: day, inMonth: inMonth))
                        .overlay(RoundedRectangle(cornerRadius: 3)
                            .stroke(isToday ? Color.orange : Color.clear, lineWidth: 1))
                }
            }
        }
        .padding(6)
        .background(Color(hex: settings.softHex).opacity(max(0.2, min(settings.homeAlpha, 1))))
        .overlay(RoundedRectangle(cornerRadius: 10)
            .stroke(isCurrent ? Color(hex: settings.themeHex) : Color.clear, lineWidth: 2))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .onTapGesture {
            withAnimation { month = monthDate; mode = .month }
        }
    }
    private func cellTint(day: Date, inMonth: Bool) -> Color {
        guard inMonth else { return .clear }
        if store.holiday(on: day) != nil { return Color.red.opacity(0.18) }
        guard settings.shiftEnabled else { return .clear }
        return store.shiftColor(store.shift(on: day)).opacity(min(max(settings.shiftAlpha, 0), 0.35))
    }

    private var weekDays: [Date] {
        let cal = Calendar.hk
        let weekday = cal.component(.weekday, from: anchorDay)
        let offset = (weekday - settings.weekStart + 7) % 7
        let start = anchorDay.adding(days: -offset)
        return (0..<7).map { start.adding(days: $0) }
    }
    private var weekView: some View {
        VStack(spacing: 2) {
            weekdayHeader
            weekRow293(days: weekDays, monthRef: nil)
                .padding(.horizontal, 4)
        }
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) else { return }
            if v.translation.width < -40 { anchorDay = anchorDay.adding(days: 7) }
            else if v.translation.width > 40 { anchorDay = anchorDay.adding(days: -7) }
        })
    }

    private var todayView: some View {
        VStack(alignment: .leading, spacing: 8) {
            DayCell(day: anchorDay, inMonth: true, highlightShift: highlightShift)
                .frame(height: 120)
                .onTapGesture { selectedDay = anchorDay }
            let countdowns = store.upcomingAnniversaries.filter { $0.showCountdown }.prefix(3)
            if !countdowns.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(countdowns)) { a in
                        Text("\(a.iconDisplay295)\(a.name) \(a.countdownText)")
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color(hex: settings.softHex))
                            .foregroundColor(Color(hex: settings.softHex).readableTextColor)
                            .clipShape(Capsule())
                            .onTapGesture { selectedDay = a.nextDate() }
                    }
                }
            }
            Text("📋 \(store.t("events"))").font(.headline).foregroundColor(ink)
            let evs = store.events(on: anchorDay)
            if evs.isEmpty { Text("未有事件").font(.caption).foregroundColor(ink.opacity(0.7)) }
            ForEach(evs) { e in
                HStack {
                    Text((e.kind == .important ? "★" : (e.kind == .todo ? (e.done ? "☑" : "☐") : "")) + e.iconDisplay + e.title)
                        .foregroundColor(ink)
                    Spacer()
                    if !e.location.isEmpty { Text(e.location).font(.caption).foregroundColor(ink.opacity(0.7)) }
                }
                .contentShape(Rectangle())
                .onTapGesture { selectedDay = anchorDay }
            }
            Button("↩ 返去今日") { anchorDay = Date().dayStart }
                .font(.caption)
                .opacity(anchorDay.key == Date().key ? 0 : 1)
        }
        .padding(.horizontal)
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.width) > abs(v.translation.height) else { return }
            if v.translation.width < -40 { anchorDay = anchorDay.adding(days: 1) }
            else if v.translation.width > 40 { anchorDay = anchorDay.adding(days: -1) }
        })
    }

    // 本月事務: this month's events + anniversaries (Android parity)
    // v1-293:淨顯示顯示緊嗰個月發生嘅事項(跨月入嚟嘅照計,
    // 跟Android截圖),完成咗嘅代辦唔顯示;字加大跟Android卡片
    // (圖標+日期/班次行+標題),代辦右邊剔格撳完成即刻消失,
    // 完成咗嘅喺撳入嗰日嘅日詳情仲睇得返同取消完成。
    private var monthAffairs: some View {
        let affairs = store.monthAffairs(month)
        let evs293 = affairs.events.filter { !($0.kind == .todo && $0.done) }
        return VStack(alignment: .leading, spacing: 6) {
            BannerAdPlaceholder295()   // v295 本月事務上面橫額廣告預留位
            HStack(spacing: 8) {
                Text("📋 \(store.t("monthAffairs"))")
                    .font(.system(size: fs(17), weight: .bold)).foregroundColor(ink)
                Spacer()
                Button { showVoice = true } label: {
                    capsule287(Text("🗣️").font(.system(size: fs(14))))
                }
                .buttonStyle(Press3D293())
                .accessibilityLabel(store.t("voice"))
                .tutorialAnchor303("voiceBtn")
                Button {
                    // v299 首次入搜尋先出教學,之後先開搜尋(跟Android)
                    if TutorialStore299.isSeen(.search) {
                        showSearch = true
                    } else {
                        showSearchTut299 = true
                    }
                } label: {
                    capsule287(Text("🔍").font(.system(size: fs(14))))
                }
                .buttonStyle(Press3D293())
                .accessibilityLabel(store.t("search"))
                .tutorialAnchor303("searchBtn")
                Button { showShareChoice289 = true } label: {
                    capsule287(Text("分享").font(.subheadline.bold()))
                }
                .buttonStyle(Press3D293())
                .accessibilityLabel("分享")
            }
            if evs293.isEmpty && affairs.anniversaries.isEmpty {
                Text("本月未有事務").font(.subheadline).foregroundColor(ink.opacity(0.7))
            }
            // v298 拆走內層ScrollView:卡片直接排,跟成版一齊捲
            VStack(alignment: .leading, spacing: 8) {
                    ForEach(evs293) { e in
                        affairCard293(e)
                    }
                    ForEach(affairs.anniversaries) { a in
                        let next = a.nextDate(from: Calendar.hk.date(
                            from: Calendar.hk.dateComponents([.year, .month], from: month)) ?? month)
                        HStack(spacing: 10) {
                            Text(a.iconDisplay295).font(.system(size: fs(26)))
                                .frame(width: 44, height: 44)
                                .background(Color.white.opacity(0.75))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(next.key) \(weekdayName293(next))")
                                    .font(.system(size: fs(13))).foregroundColor(ink.opacity(0.85))
                                Text(a.name)
                                    .font(.system(size: fs(16), weight: .semibold))
                                    .foregroundColor(ink).lineLimit(2)
                            }
                            Spacer()
                            if a.showCountdown {
                                Text(a.countdownText)
                                    .font(.system(size: fs(13), weight: .bold))
                                    .foregroundColor(ink)
                            }
                        }
                        .padding(10)
                        .background(LinearGradient(
                            colors: [Color(hex: "#F9A8D4").opacity(0.85),
                                     Color(hex: "#EC4899").opacity(0.65)],
                            startPoint: .top, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .shadow(color: .black.opacity(0.22), radius: 3, x: 0, y: 2)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedDay = next }
                    }
            }
            .padding(.bottom, 4)
        }
        .padding(.horizontal)
    }
    private func weekdayName293(_ d: Date) -> String {
        let names = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
        return names[Calendar.hk.component(.weekday, from: d) - 1]
    }
    private func affairCard293(_ e: CalEvent) -> some View {
        let cal = Calendar.hk
        let totalDays = e.durationDays + 1
        let shift = settings.shiftEnabled ? store.shift(on: e.start) : ""
        let dateLine = e.durationDays > 0
            ? "\(e.start.key) \(weekdayName293(e.start))\(shift.isEmpty ? "" : " · \(shift)班") · \(cal.component(.month, from: e.start))月\(cal.component(.day, from: e.start))日–\(cal.component(.month, from: e.end))月\(cal.component(.day, from: e.end))日 · 共\(totalDays)日"
            : "\(e.start.key) \(weekdayName293(e.start))\(shift.isEmpty ? "" : " · \(shift)班")"
        let cardColor: Color = e.kind == .todo ? Color(hex: "#2F9E44")
            : (e.kind == .important ? Color(hex: "#D64545") : Color(hex: settings.themeHex))
        return HStack(spacing: 10) {
            Group {
                if let d = e.imageData, let ui = UIImage(data: d) {
                    Image(uiImage: ui).resizable().scaledToFill()
                } else {
                    Text(e.iconDisplay.isEmpty ? (e.kind == .todo ? "✅" : "📌") : e.iconDisplay)
                        .font(.system(size: fs(26)))
                }
            }
            .frame(width: 44, height: 44)
            .background(Color.white.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(dateLine)
                    .font(.system(size: fs(13)))
                    .foregroundColor(cardColor.readableTextColor.opacity(0.92))
                    .lineLimit(2)
                Text((e.kind == .important ? "★ " : "") + e.title
                     + (e.kind == .todo ? "（代辦）" : ""))
                    .font(.system(size: fs(16), weight: .semibold))
                    .foregroundColor(cardColor.readableTextColor).lineLimit(2)
                if !e.location.isEmpty {
                    Text("📍 \(e.location)")
                        .font(.system(size: fs(13)))
                        .foregroundColor(cardColor.readableTextColor.opacity(0.9))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if e.kind == .todo {
                // v1-293 代辦剔格加返右邊:撳完成即刻喺本月事務消失,
                // 日詳情入面仲有得取消完成,唔會唔見咗搵唔返
                Button {
                    var copy = e; copy.done = true; store.upsertEvent(copy)
                } label: {
                    Image(systemName: "square")
                        .font(.system(size: fs(26), weight: .semibold))
                        .foregroundColor(cardColor.readableTextColor)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(Press3D293())
                .accessibilityLabel("完成代辦")
            }
        }
        .padding(10)
        .background(LinearGradient(
            colors: [cardColor.opacity(0.92), cardColor.opacity(0.68)],
            startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14)
            .stroke(Color.white.opacity(0.45), lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 3, x: 0, y: 2)
        .contentShape(Rectangle())
        .onTapGesture { selectedDay = e.start }
    }
}


struct DayID: Identifiable { let date: Date; var id: String { date.key } }

// MARK: - Day cell: 4 shift display modes (Android v1-118/119)
// 1 circle around first char, 2 whole-cell + char, 3 whole-cell no char,
// 4 pure shift (large). shiftAlpha = shift colour transparency.
struct DayCell: View {
    @EnvironmentObject var store: Store
    @AppStorage("dayday.weatherFxPreview314") private var weatherFxPreview315 = "" // v315熱熔
    let day: Date
    let inMonth: Bool
    let highlightShift: String?
    var hideSpan293: Bool = false // v1-293 跨日事項由橫條顯示,格入面唔重覆chip

    private var settings: AppSettings { store.data.settings }
    private var shift: String { store.shift(on: day) }   // "" when shiftEnabled == false
    private var shiftColor: Color { store.shiftColor(shift) }
    private var alpha: Double { min(max(settings.shiftAlpha, 0), 1) }
    private var mode: Int { settings.shiftEnabled ? settings.shiftDisplayMode : 0 }
    private var ink: Color {
        if (mode == 2 || mode == 3 || mode == 4) && !shift.isEmpty && alpha > 0.4 {
            return store.textColor(on: shiftColor)
        }
        return store.pageInk295(for: .home)
    }
    private func fs(_ n: CGFloat) -> CGFloat {
        n * CGFloat(min(max(settings.uiScale, 0.8), 2.0))
    }
    // v1-289 該日記數總額:直接讀store記數記錄,改/刪即時跟住變
    private var dayMoney289: (income: Int, expense: Int) {
        var income = 0
        var expense = 0
        for e in store.data.expenses where e.date.key == day.key {
            if e.isIncome { income += e.amountCents } else { expense += e.amountCents }
        }
        return (income, expense)
    }

    var body: some View {
        let holiday = store.holiday(on: day)
        let isToday = day.key == Date().key
        let evs = store.events(on: day).filter { !hideSpan293 || $0.durationDays == 0 }
        let annivs = store.anniversaries(on: day)
        let money289 = dayMoney289
        let hasMoney289 = money289.income > 0 || money289.expense > 0
        let dimmed = highlightShift != nil && highlightShift != shift
        let todayRing: Color = settings.fluorescentEnabled
            ? Color(hex: settings.fluorescentHex) : .orange
        Group {
            if mode == 4 && !shift.isEmpty {
                pureShiftCell(holiday: holiday, evs: evs, annivs: annivs)
            } else {
                standardCell(holiday: holiday, evs: evs, annivs: annivs,
                             hasMoney289: hasMoney289)
            }
        }
        .padding(3)
        .frame(height: 74, alignment: .topLeading)
        .background(cellBackground(holiday: holiday))
        // v1-289 記數金額標籤釘喺格底(跟Android白底條):
        // 支出紅字靠右(-$16),收入綠字(+$),兩樣都有就收入左支出右,
        // 唔遮日期/班次/勞字(嗰啲喺格頂)
        .overlay(alignment: .bottom) {
            if hasMoney289 {
                HStack(spacing: 2) {
                    if money289.income > 0 && money289.expense > 0 {
                        Text(dayMoneyLabel289(cents: money289.income, isIncome: true))
                            .foregroundColor(Color(hex: "#15803D"))
                        Spacer(minLength: 0)
                        Text(dayMoneyLabel289(cents: money289.expense, isIncome: false))
                            .foregroundColor(.red)
                    } else if money289.expense > 0 {
                        Spacer(minLength: 0)
                        Text(dayMoneyLabel289(cents: money289.expense, isIncome: false))
                            .foregroundColor(.red)
                    } else {
                        Spacer(minLength: 0)
                        Text(dayMoneyLabel289(cents: money289.income, isIncome: true))
                            .foregroundColor(Color(hex: "#15803D"))
                    }
                }
                .font(.system(size: fs(8.5), weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.55)
                .padding(.horizontal, 4).padding(.vertical, 1.5)
                .background(Color.white.opacity(0.88))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .padding(.horizontal, 2).padding(.bottom, 2)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            // diary mark bottom-right (Android v1-117);
            // v1-289 有金額標籤嗰陣升上少少,唔好遮住金額
            if store.hasDiary(on: day) {
                Text("📓").font(.system(size: fs(9)))
                    .padding(.trailing, 2)
                    .padding(.bottom, hasMoney289 ? 17 : 2)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(isToday ? todayRing
                    : (highlightShift == shift && highlightShift != nil && !shift.isEmpty
                       ? shiftColor
                       // v1-289 勞工假期格紅框(跟Android截圖25/26/1號格)
                       : (holiday?.1 == true ? Color.red : Color.clear)),
                    // v1-288 今日雙框:外框粗
                    lineWidth: isToday ? 2.5
                        : (highlightShift == shift && highlightShift != nil) ? 2
                        : (holiday?.1 == true ? 1.4 : 0)))
        .overlay {
            // v1-288 今日雙框:內框幼,唔遮數字同班次
            if isToday {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(todayRing.opacity(0.75), lineWidth: 1)
                    .padding(3)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .opacity(inMonth ? (dimmed ? 0.35 : 1) : 0.35)
    }

    private func cellBackground(holiday: (String, Bool)?) -> Color {
        if (mode == 2 || mode == 3 || mode == 4) && !shift.isEmpty {
            return shiftColor.opacity(alpha)
        }
        // v1-288 假期格唔好冇咗底:照用其他日子嘅底色,
        // 只係加深少少紅色調,唔再用淡紅取代成格底。
        if holiday != nil {
            return Color(hex: settings.softHex)
                .opacity(max(0.45, min(settings.homeAlpha, 1)))
        }
        return Color(hex: settings.softHex).opacity(max(0.2, min(settings.homeAlpha, 1)))
    }

    // v1-289「勞」細紅標:右上角紅圓白字,唔遮日期同班次
    private var labourBadge289: some View {
        Text("勞").font(.system(size: fs(8), weight: .bold))
            .foregroundColor(.white)
            .frame(width: fs(14), height: fs(14))
            .background(Color.red).clipShape(Circle())
    }
    // v1-289 假期名紅字細行:白底圓角條,長名最多兩行自動縮
    private func holidayName289(_ name: String) -> some View {
        Text(name)
            .font(.system(size: fs(8), weight: .bold))
            .foregroundColor(.red)
            .lineLimit(2).minimumScaleFactor(0.65)
            .padding(.horizontal, 3).padding(.vertical, 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    // v315 高溫熱熔:≥33°C(或面板預覽熱熔)約1/3日期數字拉長滴落變橙,循環生返
    private var heatMelt315: Bool {
        if weatherFxPreview315 == "heat" { return true }
        guard weatherFxPreview315.isEmpty, settings.weatherEffects,
              let t = UserDefaults.standard.object(forKey: "dayday.weather.temp290") as? Double
        else { return false }
        return t >= 33
    }
    @ViewBuilder private var dayNumber315: some View {
        let d = Calendar.hk.component(.day, from: day)
        if heatMelt315 && d % 3 == 0 {
            TimelineView(.animation) { tl in
                let cycle = (tl.date.timeIntervalSinceReferenceDate
                    + Double(d) * 0.7).truncatingRemainder(dividingBy: 9) / 9
                let melt = cycle < 0.55 ? cycle / 0.55 : max(0, 1 - (cycle - 0.55) / 0.45)
                Text("\(d)")
                    .lineLimit(1).minimumScaleFactor(0.45)
                    .foregroundColor(Color.orange.opacity(0.55 + 0.45 * melt))
                    .scaleEffect(x: 1 - 0.12 * melt, y: 1 + 0.55 * melt, anchor: .top)
                    .offset(y: 5 * melt)
                    .opacity(1 - 0.25 * melt)
            }
        } else {
            Text("\(d)")
                .lineLimit(1).minimumScaleFactor(0.45)
                .foregroundColor(day.key == Date().key ? .red : ink)
        }
    }
    private func standardCell(holiday: (String, Bool)?, evs: [CalEvent],
                              annivs: [Anniversary], hasMoney289: Bool) -> some View {
        // v1-289 格位有限:有假期名/金額標籤嗰陣事件少顯示一項,
        // 唔好俾格底金額條遮住事件字
        let shownEvs = max(1, 3 - (holiday != nil ? 1 : 0) - (hasMoney289 ? 1 : 0))
        return VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 2) {
                dayNumber315
                    .font(.system(size: fs(12), weight: .bold))
                    .layoutPriority(2)
                Spacer(minLength: 0)
                if mode == 1 && !shift.isEmpty {
                    // circle around the shift's first character
                    Text(store.shiftFirstChar(shift))
                        .font(.system(size: fs(10), weight: .bold))
                        .foregroundColor(alpha > 0.4 ? store.textColor(on: shiftColor) : ink)
                        .frame(width: fs(19), height: fs(19))
                        .background(Circle().fill(shiftColor.opacity(alpha)))
                } else if mode == 2 && !shift.isEmpty {
                    Text(store.shiftFirstChar(shift))
                        .font(.system(size: fs(11), weight: .bold))
                        .foregroundColor(ink)
                }
                // mode 3: whole-cell colour, no character
                // v1-289 勞字搬去右上角(以前黐住日期左邊),
                // 班次圓圈喺佢左邊,兩個都唔遮日期
                if holiday?.1 == true {
                    labourBadge289
                }
            }
            if settings.showLunar {
                Text(store.lunarText(day)).font(.system(size: fs(8))).foregroundColor(ink.opacity(0.75))
            }
            if let h = holiday {
                holidayName289(h.0)
            }
            ForEach(Array(annivs.prefix(1))) { a in
                Text(a.iconDisplay295 + a.name)
                    .font(.system(size: fs(8))).foregroundColor(ink).lineLimit(1)
            }
            ForEach(Array(evs.prefix(shownEvs))) { e in
                let chip = e.kind == .important ? Color.red : Color(hex: settings.themeHex)
                Text((e.kind == .important ? "★" : (e.kind == .todo ? (e.done ? "☑" : "☐") : "")) + e.iconDisplay + e.title)
                    .font(.system(size: fs(8)))
                    .strikethrough(e.kind == .todo && e.done)
                    .lineLimit(1)
                    .padding(.horizontal, 2)
                    .background(chip.opacity(0.85))
                    .foregroundColor(store.textColor(on: chip))
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            if evs.count > shownEvs {
                Text("+另外\(evs.count - shownEvs)項").font(.system(size: fs(8))).foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func pureShiftCell(holiday: (String, Bool)?, evs: [CalEvent],
                               annivs: [Anniversary]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                Text("\(Calendar.hk.component(.day, from: day))")
                    .font(.system(size: fs(10), weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.45).layoutPriority(2)
                    .foregroundColor(day.key == Date().key || holiday != nil ? .red : ink)
                Spacer(minLength: 0)
                if !annivs.isEmpty { Text(annivs[0].iconDisplay295).font(.system(size: fs(9))) }
                // v1-289 純班次模式一樣右上角勞字
                if holiday?.1 == true {
                    labourBadge289
                }
            }
            if let h = holiday {
                holidayName289(h.0)
            }
            Spacer(minLength: 0)
            Text(store.shiftLabel(shift))
                .font(.system(size: fs(26), weight: .heavy))
                .foregroundColor(ink)
                .lineLimit(1).minimumScaleFactor(0.5)
            if !evs.isEmpty {
                HStack(spacing: 2) {
                    ForEach(Array(evs.prefix(4))) { _ in
                        Circle().fill(ink.opacity(0.7)).frame(width: 4, height: 4)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Roster share image (watermark: DaYDaY only, Android v1-124)
struct RosterShareCard: View {
    @EnvironmentObject var store: Store
    let month: Date
    var body: some View {
        let cal = Calendar.hk
        let first = cal.date(from: cal.dateComponents([.year, .month], from: month)) ?? month
        let offset = (cal.component(.weekday, from: first) - store.data.settings.weekStart + 7) % 7
        let start = first.adding(days: -offset)
        let days = (0..<42).map { start.adding(days: $0) }
        let all = ["日", "一", "二", "三", "四", "五", "六"]
        let s = store.data.settings.weekStart - 1
        let weekdays = (0..<7).map { all[(s + $0) % 7] }
        let c = cal.dateComponents([.year, .month], from: month)
        return ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 8) {
                Text("\(c.year ?? 0)年\(c.month ?? 0)月更表")
                    .font(.system(size: 30, weight: .bold))
                HStack(spacing: 4) {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w).font(.system(size: 16, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .foregroundColor(w == "日" ? .red : (w == "六" ? .blue : .black))
                    }
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(days, id: \.self) { day in
                        let inMonth = cal.component(.month, from: day) == cal.component(.month, from: month)
                        let shift = store.shift(on: day)
                        VStack(spacing: 2) {
                            Text("\(cal.component(.day, from: day))")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(store.holiday(on: day) != nil ? .red : .black)
                            Text(shift.isEmpty ? " " : store.shiftLabel(shift))
                                .font(.system(size: 17, weight: .heavy))
                                .foregroundColor(.black)
                        }
                        .frame(maxWidth: .infinity).frame(height: 62)
                        .background(shift.isEmpty
                                    ? Color(hex: store.data.settings.softHex)
                                    : store.shiftColor(shift).opacity(min(max(store.data.settings.shiftAlpha, 0.25), 1)))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .opacity(inMonth ? 1 : 0.35)
                    }
                }
            }
            .padding(24)
            Text("DaYDaY")
                .font(.system(size: 20, weight: .heavy))
                .foregroundColor(.black.opacity(0.35))
                .padding(14)
        }
        .frame(width: 700)
        .background(Color.white)
    }
}

// MARK: - Day detail: 事件 → 日記 → 記數 → 紀念日 (Android order)
struct DayView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let date: Date
    @State private var editing: CalEvent? = nil
    @State private var adding = false
    @State private var editingAnniv: Anniversary? = nil
    @State private var addingAnniv = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text(date.key).font(.headline)
                        if store.data.settings.shiftEnabled && !store.shift(on: date).isEmpty {
                            Text(store.shiftLabel(store.shift(on: date)) + "班")
                                .font(.caption.bold())
                                .foregroundColor(store.textColor(on: store.shiftColor(store.shift(on: date))))
                                .padding(.horizontal, 8).padding(.vertical, 2)
                                .background(store.shiftColor(store.shift(on: date))).clipShape(Capsule())
                        }
                        if let h = store.holiday(on: date) { Text(h.0).foregroundColor(.red).font(.caption) }
                        Spacer()
                        if store.data.settings.shiftEnabled {
                            Menu("改班") {
                                ForEach(store.allShiftNames, id: \.self) { name in
                                    Button(store.shiftLabel(name)) {
                                        store.data.settings.overrides[date.key] = name
                                    }
                                }
                                Button("清除覆寫", role: .destructive) {
                                    store.data.settings.overrides[date.key] = nil
                                }
                            }
                        }
                    }
                }
                Section("📅 \(store.t("events"))") {
                    ForEach(store.events(on: date)) { e in
                        HStack {
                            if e.kind == .todo {
                                Button { toggleDone(e) } label: {
                                    Image(systemName: e.done ? "checkmark.square.fill" : "square")
                                }
                            }
                            VStack(alignment: .leading) {
                                Text((e.kind == .important ? "★" : "") + e.iconDisplay + e.title)
                                    .strikethrough(e.kind == .todo && e.done)
                                if !e.location.isEmpty {
                                    Text(e.location).font(.caption).foregroundColor(.secondary)
                                }
                                if e.durationDays > 0 {
                                    Text("\(e.start.key) – \(e.end.key)").font(.caption2).foregroundColor(.secondary)
                                }
                                if let m = e.reminderMinutes {
                                    Text("🔔 提前\(m)分鐘提醒").font(.caption2).foregroundColor(.secondary)
                                }
                                if e.alarmDate != nil {
                                    Text("⏰ 已 set 鬧鐘提醒").font(.caption2).foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                            if e.hasTime {
                                Text(e.time, style: .time).font(.caption).foregroundColor(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { editing = e }
                    }
                    Button("＋ 新增事件") { adding = true }
                }
                Section("📓 \(store.t("diary"))") {
                    NavigationLink {
                        DiaryView(date: date)
                    } label: {
                        HStack {
                            Text(store.data.diary[date.key].map { String($0.prefix(60)) }
                                 ?? (store.hasDiary(on: date) ? "（有相）" : "未寫日記，撳入去寫"))
                                .foregroundColor(store.hasDiary(on: date) ? .primary : .secondary)
                                .lineLimit(2)
                            Spacer()
                            if !store.diaryPhotos(on: date).isEmpty {
                                Text("🖼️\(store.diaryPhotos(on: date).count)").font(.caption)
                            }
                        }
                    }
                }
                Section("🧮 \(store.t("money"))") {
                    let total = store.dayExpenseTotal(date)
                    let income = store.data.expenses
                        .filter { $0.date.key == date.key && $0.isIncome }
                        .reduce(0) { $0 + $1.amountCents }
                    NavigationLink { MoneyView() } label: {
                        Text(total == 0 && income == 0
                             ? "今日未有記數"
                             : "支出 \(money(total))" + (income > 0 ? " · 收入 \(money(income))" : ""))
                    }
                }
                Section("🎂 \(store.t("anniversary"))") {
                    ForEach(store.anniversaries(on: date)) { a in
                        anniversaryRow(a)
                    }
                    ForEach(Array(store.upcomingAnniversaries.filter { $0.showCountdown }.prefix(3))) { a in
                        if !a.occurs(on: date) {
                            HStack {
                                Text("\(a.iconDisplay295)\(a.name)").foregroundColor(.secondary)
                                Spacer()
                                Text(a.countdownText).font(.caption).foregroundColor(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editingAnniv = a }
                        }
                    }
                    Button("＋ 新增紀念日") { addingAnniv = true }
                }
            }
            .navigationTitle("當日")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .sheet(isPresented: $adding) {
                EventEditView(event: CalEvent(start: date, end: date), isNew: true)
            }
            .sheet(item: $editing) { e in EventEditView(event: e, isNew: false) }
            .sheet(isPresented: $addingAnniv) {
                AnniversaryEditView(anniversary: Anniversary(date: date), isNew: true)
            }
            .sheet(item: $editingAnniv) { a in AnniversaryEditView(anniversary: a, isNew: false) }
        }
    }
    private func anniversaryRow(_ a: Anniversary) -> some View {
        HStack {
            Text("\(a.iconDisplay295)\(a.name)")
            Spacer()
            if a.showCountdown {
                Text(a.countdownText).font(.caption.bold()).foregroundColor(.red)
            }
            if a.reminderMinutes != nil { Text("🔔").font(.caption) }
        }
        .contentShape(Rectangle())
        .onTapGesture { editingAnniv = a }
    }
    private func toggleDone(_ e: CalEvent) {
        var copy = e; copy.done.toggle(); store.upsertEvent(copy)
    }
}

struct EventEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var event: CalEvent
    let isNew: Bool
    @State private var confirmDelete = false
    @State private var customEmoji = ""
    @State private var eventPhotoItem295: PhotosPickerItem? = nil

    var body: some View {
        NavigationStack {
            Form {
                TextField("標題（必填）", text: $event.title)
                Picker("種類", selection: $event.kind) {
                    ForEach(EventKind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                Picker("圖示", selection: $event.icon) {
                    ForEach(eventIcons, id: \.self) { id in
                        Text(id.isEmpty ? "∅ 無圖示"
                             : "\(presetIconEmoji295[id] ?? "📌") \(presetIconLabel295[id] ?? "")")
                            .tag(id)
                    }
                    if event.icon.hasPrefix("emoji:") {
                        Text(event.iconDisplay).tag(event.icon)
                    } else if !event.icon.isEmpty && !eventIcons.contains(event.icon) {
                        Text(event.iconDisplay).tag(event.icon)
                    }
                }
                // v1-49 custom emoji illustration
                HStack {
                    Text(event.iconDisplay.isEmpty ? "🖼️" : event.iconDisplay)
                        .font(.title3)
                        .frame(width: 40, height: 40)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    TextField("自訂 emoji 插圖（飛個 emoji 入去）", text: $customEmoji)
                        .onChange(of: customEmoji) { v in
                            let e = firstEmoji(v)
                            if !e.isEmpty { event.icon = "emoji:" + e }
                        }
                    if event.icon.hasPrefix("emoji:") {
                        Button("清除") { event.icon = ""; customEmoji = "" }
                            .font(.caption)
                    }
                }
                DatePicker("開始日期", selection: $event.start, displayedComponents: .date)
                DatePicker("結束日期", selection: $event.end, displayedComponents: .date)
                Toggle("有時間", isOn: $event.hasTime)
                if event.hasTime {
                    DatePicker("時間", selection: $event.time, displayedComponents: .hourAndMinute)
                }
                Picker("重覆", selection: $event.repeatRule) {
                    ForEach(RepeatRule.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                Section("提醒 / 鬧鐘") {
                    Toggle("提前提醒", isOn: Binding(
                        get: { event.reminderMinutes != nil },
                        set: { event.reminderMinutes = $0 ? (event.reminderMinutes ?? 30) : nil }))
                    if event.reminderMinutes != nil {
                        HStack {
                            Text("提前")
                            TextField("分鐘", value: Binding(
                                get: { event.reminderMinutes ?? 30 },
                                set: { event.reminderMinutes = min(max($0, 1), 10080) }),
                                      format: .number)
                                .keyboardType(.numberPad)
                                .frame(width: 80)
                            Text("分鐘（1–10080，即最多 7 日）").font(.caption).foregroundColor(.secondary)
                            Spacer()
                            Menu("快揀") {
                                ForEach([5, 15, 30, 60, 180, 1440, 10080], id: \.self) { m in
                                    Button(m >= 1440 ? "\(m / 1440)日" : "\(m)分鐘") {
                                        event.reminderMinutes = m
                                    }
                                }
                            }
                        }
                        Stepper("微調", value: Binding(
                            get: { event.reminderMinutes ?? 30 },
                            set: { event.reminderMinutes = min(max($0, 1), 10080) }),
                                in: 1...10080, step: 5)
                    }
                    Toggle("⏰ 鬧鐘提醒", isOn: Binding(
                        get: { event.alarmDate != nil },
                        set: { event.alarmDate = $0 ? (event.alarmDate ?? defaultAlarm) : nil }))
                    if event.alarmDate != nil {
                        DatePicker("鬧鐘日期時間", selection: Binding(
                            get: { event.alarmDate ?? defaultAlarm },
                            set: { event.alarmDate = $0 }),
                                   displayedComponents: [.date, .hourAndMinute])
                    }
                    Text("iOS 只可以彈通知加聲，唔可以好似 Android 咁全屏鬧鐘響鈴；靜音模式／專注模式可能會靜咗佢。")
                        .font(.caption).foregroundColor(.secondary)
                }
                // v295 事件上傳圖片：跟事件儲存，入備份/雲端
                Section("事件圖片") {
                    if let d = event.imageData, let ui = UIImage(data: d) {
                        Image(uiImage: ui).resizable().scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        Button("刪除圖片", role: .destructive) { event.imageData = nil }
                    }
                    PhotosPicker(selection: $eventPhotoItem295, matching: .images) {
                        Text(event.imageData == nil ? "📷 上傳圖片" : "📷 更換圖片")
                    }
                }
                TextField("地點", text: $event.location)
                TextField("詳細內容", text: $event.details, axis: .vertical).lineLimit(3...6)
                if !isNew {
                    Button("刪除事件", role: .destructive) { confirmDelete = true }
                }
            }
            .navigationTitle(isNew ? "新增事件" : "編輯事件")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        if event.end < event.start { event.end = event.start }
                        if let m = event.reminderMinutes {
                            event.reminderMinutes = min(max(m, 1), 10080)
                        }
                        store.upsertEvent(event); AdsManager.shared.recordCountingAction(source: .event, adsRemoved: store.adsRemovedEffective); dismiss()
                    }.disabled(event.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: eventPhotoItem295) { item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        event.imageData = downscaledJPEG(data)
                    }
                    eventPhotoItem295 = nil
                }
            }
            .confirmationDialog("確定刪除？", isPresented: $confirmDelete) {
                Button("確定刪除", role: .destructive) { store.deleteEvent(event); dismiss() }
                Button("取消", role: .cancel) {}
            }
        }
    }
    private var defaultAlarm: Date {
        let t = Calendar.hk.dateComponents([.hour, .minute], from: event.time)
        return Calendar.hk.date(bySettingHour: event.hasTime ? (t.hour ?? 9) : 9,
                                minute: event.hasTime ? (t.minute ?? 0) : 0,
                                second: 0, of: event.start) ?? event.start
    }
}

// MARK: - Anniversaries
struct AnniversaryListView: View {
    @EnvironmentObject var store: Store
    @State private var editing: Anniversary? = nil
    @State private var adding = false
    var body: some View {
        List {
            ForEach(store.upcomingAnniversaries) { a in
                HStack {
                    Text("\(a.iconDisplay295)\(a.name)")
                    VStack(alignment: .leading) {
                        Text(a.nextDate().key).font(.caption).foregroundColor(.secondary)
                        Text(a.repeatMonthly ? "每月重覆" : "每年重覆")
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    Spacer()
                    if a.showCountdown {
                        Text(a.countdownText).font(.caption.bold()).foregroundColor(.red)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { editing = a }
            }
            .onDelete { idx in
                let sorted = store.upcomingAnniversaries
                for i in idx { store.deleteAnniversary(sorted[i]) }
            }
            if store.data.anniversaries.isEmpty {
                Text("未有紀念日").foregroundColor(.secondary)
            }
        }
        .navigationTitle("🎂 \(store.t("anniversary"))")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("＋") { adding = true }
            }
        }
        .sheet(isPresented: $adding) {
            AnniversaryEditView(anniversary: Anniversary(), isNew: true)
        }
        .sheet(item: $editing) { a in AnniversaryEditView(anniversary: a, isNew: false) }
    }
}

struct AnniversaryEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var anniversary: Anniversary
    let isNew: Bool
    @State private var confirmDelete = false
    private let icons = ["🎂", "💕", "🎉", "👶", "💍", "🏠", "🎓", "⭐", "📌"]

    var body: some View {
        NavigationStack {
            Form {
                TextField("名稱（必填）", text: $anniversary.name)
                HStack {
                    Text("圖示")
                    Spacer()
                    ForEach(icons, id: \.self) { icon in
                        Text(icon)
                            .padding(4)
                            .background(anniversary.icon == icon
                                        ? Color.accentColor.opacity(0.25) : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .onTapGesture { anniversary.icon = icon }
                    }
                }
                DatePicker("日期", selection: $anniversary.date, displayedComponents: .date)
                Toggle("每月重覆（唔開 = 每年）", isOn: $anniversary.repeatMonthly)
                Toggle("顯示倒數", isOn: $anniversary.showCountdown)
                if anniversary.showCountdown {
                    Text("倒數：\(anniversary.countdownText)（\(anniversary.nextDate().key)）")
                        .font(.caption).foregroundColor(.secondary)
                }
                Toggle("提醒", isOn: Binding(
                    get: { anniversary.reminderMinutes != nil },
                    set: { anniversary.reminderMinutes = $0 ? (anniversary.reminderMinutes ?? 1440) : nil }))
                if anniversary.reminderMinutes != nil {
                    HStack {
                        Text("當日朝早 9 點前")
                        TextField("分鐘", value: Binding(
                            get: { anniversary.reminderMinutes ?? 1440 },
                            set: { anniversary.reminderMinutes = min(max($0, 1), 10080) }),
                                  format: .number)
                            .keyboardType(.numberPad)
                            .frame(width: 80)
                        Text("分鐘提醒").font(.caption).foregroundColor(.secondary)
                    }
                    Stepper("微調", value: Binding(
                        get: { anniversary.reminderMinutes ?? 1440 },
                        set: { anniversary.reminderMinutes = min(max($0, 1), 10080) }),
                            in: 1...10080, step: 60)
                }
                if !isNew {
                    Button("刪除紀念日", role: .destructive) { confirmDelete = true }
                }
            }
            .navigationTitle(isNew ? "新增紀念日" : "編輯紀念日")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        anniversary.date = anniversary.date.dayStart
                        if let m = anniversary.reminderMinutes {
                            anniversary.reminderMinutes = min(max(m, 1), 10080)
                        }
                        store.upsertAnniversary(anniversary); AdsManager.shared.recordCountingAction(source: .anniversary, adsRemoved: store.adsRemovedEffective); dismiss()
                    }.disabled(anniversary.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("確定刪除？", isPresented: $confirmDelete) {
                Button("確定刪除", role: .destructive) {
                    store.deleteAnniversary(anniversary); dismiss()
                }
                Button("取消", role: .cancel) {}
            }
        }
    }
}

// MARK: - Diary with photos (Android v1-120/121/123/124)
// Import via PhotosPicker (no permission key needed), drag / pinch
// (0.35–3x) / rotate / opacity, share image with DaYDaY watermark.
struct DiaryView: View {
    @EnvironmentObject var store: Store
    let date: Date
    @State private var text: String = ""
    @State private var photos: [DiaryPhoto] = []
    @State private var selectedID: UUID? = nil
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var shareItem: ShareItem? = nil
    @State private var confirmDelete = false
    @State private var loaded = false
    @State private var editNotice295: String? = nil
    @State private var originals295: [UUID: Data] = [:]

    var body: some View {
        VStack(spacing: 8) {
            Text("📓 \(date.key)").font(.headline)
                .foregroundColor(store.pageInk295(for: .diary))
            BannerAdPlaceholder295().padding(.horizontal)  // v315 日記日期下面橫額
            ScrollView {
            VStack(spacing: 10) {
                GeometryReader { geo295 in
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(hex: store.data.settings.softHex))
                    if photos.isEmpty {
                        Text("未有相，撳下面「＋加相」")
                            .font(.caption)
                            .foregroundColor(Color(hex: store.data.settings.softHex)
                                .readableTextColor.opacity(0.75))
                    }
                    ForEach(photos) { photo in
                        DiaryPhotoItemView(photo: photo, canvasWidth295: geo295.size.width,
                                           selected: photo.id == selectedID,
                                           onSelect: { selectedID = photo.id },
                                           onCommit: { updated in commit(updated) })
                    }
                }
                .frame(width: geo295.size.width, height: 320)
                .clipped()
                }
                .frame(height: 320)
                HStack {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Text("＋加相").font(.subheadline.bold())
                    }
                    Spacer()
                    if selectedIndex != nil {
                        Button("刪除揀中嘅相", role: .destructive) {
                            if let i = selectedIndex { photos.remove(at: i) }
                            selectedID = nil
                        }.font(.caption)
                    }
                }
                if let i = selectedIndex {
                    HStack {
                        Text("半透明").font(.caption)
                        Slider(value: Binding(
                            get: { photos[i].opacity },
                            set: { photos[i].opacity = min(max($0, 0.05), 1) }),
                               in: 0.05...1)
                        Text("\(Int(photos[i].opacity * 100))%").font(.caption)
                    }
                    Text("拖拉移位 · 雙指縮放 · 雙指旋轉（唔會出框）")
                        .font(.caption2).foregroundColor(.secondary)
                    // v295 去背/裁剪/放大縮細（跟 Android 日記編輯）
                    HStack(spacing: 14) {
                        Button("✂️ 去背") { removeBackground295(i) }
                        Menu("裁剪") {
                            Button("1:1") { crop295(i, ratio: 1) }
                            Button("4:3") { crop295(i, ratio: 4.0/3.0) }
                            Button("16:9") { crop295(i, ratio: 16.0/9.0) }
                        }
                        Button("放大") { photos[i].scale = min(photos[i].scale * 1.2, 3) }
                        Button("縮細") { photos[i].scale = max(photos[i].scale / 1.2, 0.35) }
                        if originals295[photos[i].id] != nil {
                            Button("還原原圖") {
                                if let d = originals295[photos[i].id] { photos[i].imageData = d }
                            }
                        }
                    }
                    .font(.subheadline.bold())
                    if let editNotice295 {
                        Text(editNotice295).font(.caption).foregroundColor(.secondary)
                    }
                }
                TextEditor(text: $text)
                    .frame(minHeight: 140)
                    .padding(8)
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.secondary.opacity(0.3)))
            }
            .padding()
            }
            // v295 儲存/分享固定喺底，圖片放大都遮唔到
            HStack {
                Button("刪除日記", role: .destructive) { confirmDelete = true }
                Spacer()
                Button("📤 分享日記圖") {
                    let card = DiaryShareCard(date: date, text: text, photos: photos)
                        .environmentObject(store)
                    if let img = renderShareImage(card) {
                        shareItem = ShareItem(image: img)
                    }
                }
                Button("儲存") { save() }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
            }
            .padding(.horizontal).padding(.bottom, 8)
        }
        .background { PageBackgroundView(page: .diary) }
        .navigationTitle("📓 \(date.key)")
        .onAppear {
            if !loaded {
                loaded = true
                text = store.data.diary[date.key] ?? ""
                photos = store.diaryPhotos(on: date)
            }
        }
        .onChange(of: pickerItem) { item in
            guard let item = item else { return }
            Task { @MainActor in
                if let data = try? await item.loadTransferable(type: Data.self) {
                    var p = DiaryPhoto()
                    p.imageData = downscaledJPEG(data)
                    photos.append(p)
                    selectedID = p.id
                }
                pickerItem = nil
            }
        }
        .sheet(item: $shareItem) { item in ShareSheet(items: [item.image]) }
        .confirmationDialog("確定刪除成篇日記連相？", isPresented: $confirmDelete) {
            Button("確定刪除", role: .destructive) {
                store.data.diary[date.key] = nil
                store.setDiaryPhotos([], on: date)
                text = ""; photos = []; selectedID = nil
            }
            Button("取消", role: .cancel) {}
        }
    }
    private func keepOriginal295(_ i: Int) {
        if originals295[photos[i].id] == nil {
            originals295[photos[i].id] = photos[i].imageData
        }
    }
    private func crop295(_ i: Int, ratio: CGFloat) {
        keepOriginal295(i)
        guard let img = UIImage(data: photos[i].imageData),
              let cg = img.cgImage else { return }
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        var cw = w, ch = w / ratio
        if ch > h { ch = h; cw = h * ratio }
        let rect = CGRect(x: (w - cw) / 2, y: (h - ch) / 2, width: cw, height: ch)
        guard let cropped = cg.cropping(to: rect) else { return }
        let out = UIImage(cgImage: cropped, scale: img.scale,
                          orientation: img.imageOrientation)
        if let d = out.pngData() {
            photos[i].imageData = d
            editNotice295 = "已裁剪，撳儲存先入日記"
        }
    }
    private func removeBackground295(_ i: Int) {
        keepOriginal295(i)
        // v296: 只傳 Data（Sendable）入 detached，唔捉 CGImage/UIImage/
        // 畫面狀態，修 Swift concurrency 編譯錯誤。
        let sourceData296 = photos[i].imageData
        let photoID296 = photos[i].id
        if #available(iOS 17.0, *) {
            editNotice295 = "去背中…"
            Task { @MainActor in
                let outData = await Task.detached(priority: .userInitiated) {
                    Self.liftSubject296(sourceData296)
                }.value
                if let outData,
                   let idx = photos.firstIndex(where: { $0.id == photoID296 }) {
                    photos[idx].imageData = outData
                    editNotice295 = "已去背，撳儲存先入日記"
                } else {
                    editNotice295 = "去背唔成功：相入面搵唔到清楚主體，原圖冇郁"
                }
            }
        } else {
            editNotice295 = "呢部機 iOS 版本唔支援去背（要 iOS 17 或以上），原圖冇郁"
        }
    }
    // v297: availability 檢查放返入函數入面，唔好靠外層 #available
    // 穿過 Task.detached 逃逸 closure，嗰度編譯器唔保證認到。
    nonisolated private static func liftSubject296(_ data: Data) -> Data? {
        guard #available(iOS 17.0, *),
              let img = UIImage(data: data), let cg = img.cgImage
        else { return nil }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        let mask: CVPixelBuffer
        do {
            try handler.perform([request])
            guard let result = request.results?.first,
                  !result.allInstances.isEmpty
            else { return nil }
            mask = try result.generateScaledMaskForImage(
                forInstances: result.allInstances, from: handler)
        } catch {
            return nil
        }
        let input = CIImage(cgImage: cg)
        let maskImg = CIImage(cvPixelBuffer: mask)
        guard let filter = CIFilter(name: "CIBlendWithMask") else { return nil }
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(CIImage.empty(), forKey: kCIInputBackgroundImageKey)
        filter.setValue(maskImg, forKey: kCIInputMaskImageKey)
        guard let output = filter.outputImage,
              let outCG = CIContext().createCGImage(output, from: input.extent)
        else { return nil }
        return UIImage(cgImage: outCG).pngData()
    }
    private var selectedIndex: Int? {
        guard let id = selectedID else { return nil }
        return photos.firstIndex { $0.id == id }
    }
    private func commit(_ updated: DiaryPhoto) {
        if let i = photos.firstIndex(where: { $0.id == updated.id }) {
            photos[i] = updated
        }
    }
    private func save() {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            store.data.diary[date.key] = nil
        } else {
            store.data.diary[date.key] = text
        }
        store.setDiaryPhotos(photos, on: date)
        AdsManager.shared.recordCountingAction(source: .diary, adsRemoved: store.adsRemovedEffective) // v315
    }
}

struct DiaryPhotoItemView: View {
    let photo: DiaryPhoto
    var canvasWidth295: CGFloat = 350
    let selected: Bool
    let onSelect: () -> Void
    let onCommit: (DiaryPhoto) -> Void
    @State private var drag: CGSize = .zero
    @State private var pinch: CGFloat = 1
    @State private var spin: Angle = .zero

    var body: some View {
        Group {
            if let ui = UIImage(data: photo.imageData) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
            } else {
                Text("🖼️").font(.largeTitle)
            }
        }
        .frame(width: min(160 * CGFloat(photo.scale) * pinch,
                          max(canvasWidth295 - 16, 60)))
        .opacity(photo.opacity)
        .rotationEffect(.degrees(photo.rotation) + spin)
        .offset(x: CGFloat(photo.offsetX) + drag.width,
                y: CGFloat(photo.offsetY) + drag.height)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 2)
                .offset(x: CGFloat(photo.offsetX) + drag.width,
                        y: CGFloat(photo.offsetY) + drag.height)
        )
        .onTapGesture { onSelect() }
        .gesture(
            DragGesture()
                .onChanged { v in onSelect(); drag = v.translation }
                .onEnded { v in
                    var p = photo
                    let maxX = max(Double(canvasWidth295) / 2 - 40, 0)
                    p.offsetX = min(max(p.offsetX + Double(v.translation.width), -maxX), maxX)
                    p.offsetY = min(max(p.offsetY + Double(v.translation.height), -120), 120)
                    drag = .zero
                    onCommit(p)
                }
                .simultaneously(with: MagnificationGesture()
                    .onChanged { v in pinch = v }
                    .onEnded { v in
                        var p = photo
                        let cap295 = min(3.0, max(0.35, Double(canvasWidth295 - 16) / 160))
                        p.scale = min(max(photo.scale * Double(v), 0.35), cap295)
                        pinch = 1
                        onCommit(p)
                    })
                .simultaneously(with: RotationGesture()
                    .onChanged { v in spin = v }
                    .onEnded { v in
                        var p = photo
                        p.rotation = (photo.rotation + v.degrees)
                            .truncatingRemainder(dividingBy: 360)
                        spin = .zero
                        onCommit(p)
                    })
        )
    }
}

// Diary share image: date + text + photos + DaYDaY watermark (v1-123/124)
struct DiaryShareCard: View {
    @EnvironmentObject var store: Store
    let date: Date
    let text: String
    let photos: [DiaryPhoto]
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(alignment: .leading, spacing: 12) {
                Text("📓 \(date.key)").font(.system(size: 28, weight: .bold))
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color(hex: store.data.settings.softHex))
                    ForEach(photos) { photo in
                        if let ui = UIImage(data: photo.imageData) {
                            Image(uiImage: ui)
                                .resizable().scaledToFit()
                                .frame(width: 260 * CGFloat(photo.scale))
                                .opacity(photo.opacity)
                                .rotationEffect(.degrees(photo.rotation))
                                .offset(x: CGFloat(photo.offsetX) * 1.6,
                                        y: CGFloat(photo.offsetY) * 1.6)
                        }
                    }
                }
                .frame(height: 460)
                .clipped()
                if !text.isEmpty {
                    Text(text).font(.system(size: 22))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Spacer(minLength: 24)
            }
            .padding(28)
            Text("DaYDaY")
                .font(.system(size: 22, weight: .heavy))
                .foregroundColor(.black.opacity(0.35))
                .padding(16)
        }
        .frame(width: 640)
        .background(Color.white)
        .foregroundColor(.black)
    }
}

// MARK: - Search: events / diary / anniversaries
struct SearchView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let onPick: (Date) -> Void
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                let r = store.search(query)
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("打字搜尋事件、日記、紀念日").foregroundColor(.secondary)
                } else if r.isEmpty {
                    Text("搵唔到「\(query)」").foregroundColor(.secondary)
                }
                if !r.events.isEmpty {
                    Section("📅 \(store.t("events"))") {
                        ForEach(r.events) { e in
                            VStack(alignment: .leading) {
                                Text(e.iconDisplay + e.title)
                                Text(e.start.key + (e.location.isEmpty ? "" : " · \(e.location)"))
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { dismiss(); onPick(e.start) }
                        }
                    }
                }
                if !r.diary.isEmpty {
                    Section("📓 \(store.t("diary"))") {
                        ForEach(r.diary.indices, id: \.self) { i in
                            let entry = r.diary[i]
                            VStack(alignment: .leading) {
                                Text(entry.0).font(.caption.bold())
                                Text(entry.1).font(.caption).lineLimit(2)
                                    .foregroundColor(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                dismiss()
                                if let d = Date.fromKey(entry.0) { onPick(d) }
                            }
                        }
                    }
                }
                if !r.anniversaries.isEmpty {
                    Section("🎂 \(store.t("anniversary"))") {
                        ForEach(r.anniversaries) { a in
                            HStack {
                                Text("\(a.iconDisplay295)\(a.name)")
                                Spacer()
                                Text(a.countdownText).font(.caption).foregroundColor(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { dismiss(); onPick(a.nextDate()) }
                        }
                    }
                }
            }
            .tutorialAnchor303("searchList")
            .navigationTitle("🔍 \(store.t("search"))")
            .searchable(text: $query, prompt: "事件 / 日記 / 紀念日")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Voice / text add with routing (Android v1-124/125/126)
// Speech recognition needs NSSpeechRecognitionUsageDescription +
// NSMicrophoneUsageDescription in Info.plist (not editable here), so this
// uses a text field the user can dictate into with the keyboard mic.
// Prefill only: nothing saves until 確認儲存 is tapped.
struct VoiceAddView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var raw = ""
    @State private var parsed: ParsedVoiceInput? = nil
    @State private var kind: VoiceRouteKind? = nil
    @State private var title = ""
    @State private var date = Date().dayStart
    @State private var hasTime = false
    @State private var time = Date()
    @State private var amountText = ""
    @State private var isIncome = false

    var body: some View {
        NavigationStack {
            Form {
                Section("🎙️ 講或者打一句（可以用鍵盤個咪聽寫）") {
                    TextField("例如：聽日下午3點開會／午餐45蚊／媽媽生日5月20日",
                              text: $raw, axis: .vertical)
                        .lineLimit(2...4)
                    Button("解析") { analyse() }
                        .disabled(raw.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                if parsed != nil && kind == nil {
                    // 入邊樣？— rounded card, bold title, cancel top-right,
                    // three choices in a bottom row (v1-126 marked item)
                    Section {
                        VStack(spacing: 14) {
                            HStack {
                                Text("入邊樣？").font(.headline.bold())
                                Spacer()
                                Button { dismiss() } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                            Text("分唔清「\(raw)」係邊樣，揀一個：")
                                .font(.subheadline).foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            HStack(spacing: 10) {
                                ForEach([VoiceRouteKind.event, .expense, .anniversary], id: \.self) { k in
                                    Button(k.label) { kind = k }
                                        .font(.subheadline.bold())
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color(.secondarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                        .padding(6)
                    }
                }
                if let kind = kind {
                    Section("確認內容（未儲存，改完先撳儲存）") {
                        Picker("入邊樣", selection: Binding(
                            get: { kind }, set: { self.kind = $0 })) {
                            ForEach([VoiceRouteKind.event, .expense, .anniversary], id: \.self) { k in
                                Text(k.label).tag(k)
                            }
                        }
                        TextField(kind == .expense ? "備註" : "名稱", text: $title)
                        DatePicker("日期", selection: $date, displayedComponents: .date)
                        if kind == .event {
                            Toggle("有時間", isOn: $hasTime)
                            if hasTime {
                                DatePicker("時間", selection: $time,
                                           displayedComponents: .hourAndMinute)
                            }
                        }
                        if kind == .expense {
                            HStack {
                                Text("金額 HK$")
                                TextField("0", text: $amountText)
                                    .keyboardType(.decimalPad)
                            }
                            Toggle("收入（唔開 = 支出）", isOn: $isIncome)
                        }
                        Button("✓ 確認儲存") { save(kind) }
                            .font(.headline.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.red)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .disabled(!canSave(kind))
                    }
                }
            }
            .navigationTitle("🎙️ \(store.t("voice"))")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
    private func analyse() {
        let p = parseVoiceInput(raw)
        parsed = p
        title = p.title
        date = p.date
        hasTime = p.hasTime
        time = p.time
        amountText = p.amountCents > 0
            ? String(format: "%.2f", Double(p.amountCents) / 100) : ""
        isIncome = p.isIncome
        kind = p.kind == .ambiguous ? nil : p.kind
    }
    private func canSave(_ kind: VoiceRouteKind) -> Bool {
        if kind == .expense {
            return (Double(amountText) ?? 0) > 0
        }
        return !title.trimmingCharacters(in: .whitespaces).isEmpty
    }
    private func save(_ kind: VoiceRouteKind) {
        var p = ParsedVoiceInput()
        p.title = title.trimmingCharacters(in: .whitespaces)
        p.date = date.dayStart
        p.hasTime = hasTime
        p.time = time
        p.amountCents = Int(((Double(amountText) ?? 0) * 100).rounded())
        p.isIncome = isIncome
        p.raw = raw
        store.saveParsed(p, as: kind)
        // v315 語音確認儲存都計門檻(事件/記數/紀念日)
        switch kind {
        case .event: AdsManager.shared.recordCountingAction(source: .event, adsRemoved: store.adsRemovedEffective)
        case .expense: AdsManager.shared.recordCountingAction(source: .expense, adsRemoved: store.adsRemovedEffective)
        case .anniversary: AdsManager.shared.recordCountingAction(source: .anniversary, adsRemoved: store.adsRemovedEffective)
        case .ambiguous: break
        }
        dismiss()
    }
}

// MARK: - Memo
struct MemoView: View {
    @EnvironmentObject var store: Store
    // v1-289 月曆/備忘錄切換(DaYDaYApp持有,底欄已刪)
    var showMemo289: Binding<Bool>? = nil
    @State private var filter: String = "全部"
    @State private var editing: CalEvent? = nil
    @State private var editingAnniv: Anniversary? = nil
    var body: some View {
        NavigationStack {
            // v1-289 背景層放喺NavigationStack入面最底,
            // 跟主頁同一張背景圖/底色;List透明、卡半透明
            ZStack {
                PageBackgroundView(page: .memo)
                // v313 備忘頁切換掣跟月曆頁同位:月曆頁唔郁,
                // 備忘頁收埋導航欄(月曆頁本身navigationBarHidden),
                // 再留返同月曆header一樣高嘅空位先出切換條,
                // 兩頁㩒切換掣唔會跳位。header高:膠囊字fs15
                // +上下padding10,年月字fs20;大UI(>=1.05)分兩行+6。
                VStack(spacing: 6) {
                Color.clear.frame(height: memoHeaderSpacer313)
                if let showMemo289 {
                    HomeSwitchBar289(showMemo: showMemo289)
                }
                Picker("篩選", selection: $filter) {
                    ForEach(["全部", "★重要", "☑代辦", "🎂紀念日", "🛒購物"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.segmented).padding(.horizontal)
                List {
                    if filter == "🛒購物" {
                        ForEach(store.data.shopping) { item in
                            HStack {
                                Text(item.bought ? "☑" : "☐")
                                Text(item.name).strikethrough(item.bought)
                                Spacer()
                                Text("x\(item.qty) \(money(item.priceCents * item.qty))").foregroundColor(.secondary)
                            }
                        }
                    } else if filter == "🎂紀念日" {
                        ForEach(store.upcomingAnniversaries) { a in
                            HStack {
                                Text("\(a.iconDisplay295)\(a.name)")
                                Spacer()
                                if a.showCountdown {
                                    Text(a.countdownText).font(.caption.bold()).foregroundColor(.red)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editingAnniv = a }
                        }
                    } else {
                        ForEach(filtered) { e in
                            VStack(alignment: .leading) {
                                Text((e.kind == .important ? "★" : (e.kind == .todo ? (e.done ? "☑" : "☐") : "")) + e.iconDisplay + e.title)
                                    .strikethrough(e.kind == .todo && e.done)
                                Text("\(e.start.key)"
                                     + (store.data.settings.shiftEnabled && !store.shift(on: e.start).isEmpty
                                        ? " · \(store.shiftLabel(store.shift(on: e.start)))班" : "")
                                     + (e.location.isEmpty ? "" : " · \(e.location)"))
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editing = e }
                        }
                    }
                }
                // v1-289 List底透明+卡半透明,直接加喺List上面
                .pageList289()
                }
            }
            // v313 跟月曆頁一樣收埋導航欄,切換掣先同位
            .navigationBarHidden(true)
            .sheet(item: $editing) { e in EventEditView(event: e, isNew: false) }
            .sheet(item: $editingAnniv) { a in AnniversaryEditView(anniversary: a, isNew: false) }
        }
    }
    private var memoHeaderSpacer313: CGFloat {
        let scale = CGFloat(min(max(store.data.settings.uiScale, 0.8), 2.0))
        let row = max(20 * scale * 1.2, 15 * scale * 1.2 + 10)
        return store.data.settings.uiScale >= 1.05 ? row * 2 + 6 : row
    }
    private var filtered: [CalEvent] {
        var evs = store.data.events.filter { $0.end >= Date().dayStart.adding(days: -7) } // v1-274 已過去超過7日隱藏唔刪
        if filter == "★重要" { evs = evs.filter { $0.kind == .important } }
        if filter == "☑代辦" { evs = evs.filter { $0.kind == .todo } }
        return evs.sorted { a, b in
            let rank: (CalEvent) -> Int = { $0.kind == .important ? 0 : ($0.kind == .todo ? 1 : 2) }
            if a.start.key == b.start.key { return rank(a) < rank(b) }
            return a.start < b.start
        }
    }
}
