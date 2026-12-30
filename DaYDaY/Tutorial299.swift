import SwiftUI
import AVFoundation

// v299 新手教學（跟 Android 版全套逐個首次觸發，唔一次過彈晒）：
// 揀語言＋UI 大小首次開 App 已有（DaYDaYApp.swift），呢度補返
// 主頁 6 頁、語音、設定雲端、排班 3 步、排班標籤、搜尋，
// 同設定入面「🎓 新手教學手冊」重溫入口。
// 文字跟 Android 原文，iOS 冇／唔同嘅功能改返 iOS 實況：
// 語音 iOS 係打字／鍵盤聽寫、搜尋 iOS 冇記數、排班 iOS 撳「套用」
// 唔係「儲存排班設定」、記數頁冇預購清單就唔教預購。
// 舊用戶（更新前已揀語言）第一次開 v299 會一次過當全部睇咗，
// 唔會突然彈返晒出嚟；淨係新安裝先自動逐個出。

enum TutorialKind299: String, CaseIterable, Identifiable, Hashable {
    case language, home, cloud, shift, tag, search, voice
    var id: String { rawValue }
    var manualLabel: String {
        switch self {
        case .language: return "🌐 揀語言（首次入 App）"
        case .home: return "👋 主頁教學"
        case .cloud: return "☁️ 設定雲端教學"
        case .shift: return "🗓️ 排班教學"
        case .tag: return "🏷️ 排班標籤教學"
        case .search: return "🔍 搜尋教學"
        case .voice: return "🗣️ 語音教學"
        }
    }
    var cardTitle: String {
        switch self {
        case .language: return "🎓 新手教學 · 揀語言"
        case .home: return "🎓 新手教學"
        case .cloud: return "🎓 新手教學 · 雲端備份"
        case .shift: return "🎓 新手教學 · 設定排班"
        case .tag: return "🎓 新手教學 · 排班標籤"
        case .search: return "🎓 新手教學 · 搜尋"
        case .voice: return "🎓 語音教學"
        }
    }
}

enum TutorialStore299 {
    // v302 computed唔存static(UserDefaults唔係Sendable,
    // static storage喺嚴格並發檢查下係嫌疑位)
    private static var defaults: UserDefaults { .standard }
    private static func seenKey(_ kind: TutorialKind299) -> String {
        "tut299.seen.\(kind.rawValue)"
    }
    static func isSeen(_ kind: TutorialKind299) -> Bool {
        defaults.bool(forKey: seenKey(kind))
    }
    static func markSeen(_ kind: TutorialKind299) {
        defaults.set(true, forKey: seenKey(kind))
    }
    /// 更新到 v299 第一次開：已揀語言＝舊用戶，全部教學當睇咗，
    /// 唔好突然彈返晒出嚟。未揀語言＝新安裝，唔標記，
    /// 之後逐個首次觸發。只檢查一次。
    static func checkExistingUser299(languageChosen: Bool) {
        let key = "tut299.existingUserChecked"
        guard !defaults.bool(forKey: key) else { return }
        defaults.set(true, forKey: key)
        if languageChosen {
            for kind in TutorialKind299.allCases { markSeen(kind) }
        }
    }
    // 語音教學：主頁教學撳「開始使用」後 30 秒先彈（跟 Android）
    static var voiceDue299: Date? {
        let t = defaults.double(forKey: "tut299.voiceDue")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }
    static func scheduleVoice299() {
        guard !isSeen(.voice) else { return }
        defaults.set(Date().addingTimeInterval(30).timeIntervalSince1970,
                     forKey: "tut299.voiceDue")
    }
    static func clearVoiceDue299() {
        defaults.removeObject(forKey: "tut299.voiceDue")
    }
    // 排班標籤教學：set 好排班返主頁先彈（跟 Android pending 旗標）
    static var tagPending299: Bool {
        get { defaults.bool(forKey: "tut299.tagPending") }
        set { defaults.set(newValue, forKey: "tut299.tagPending") }
    }
}

struct TutorialPage299 {
    let emoji: String
    let title: String
    let body: String
}

enum TutorialContent299 {
    static func pages(for kind: TutorialKind299) -> [TutorialPage299] {
        switch kind {
        case .language:
            return [TutorialPage299(
                emoji: "🌐", title: "請選擇語言",
                body: "首次入 App 會先揀語言：繁體中文（廣東話口語）、繁體中文（書面語）、简体中文或者 English，揀完即刻生效，跟住調畫面 UI 大小先入主頁。\n\n之後想改，喺設定「🌐 多語言」隨時改得返。")]
        case .home:
            // Android 主頁教學 6 頁原文，iOS 出入位改返實況
            return [
                TutorialPage299(emoji: "👋", title: "歡迎使用 DaYDaY",
                    body: "左右撥就可以換月，今週同今日模式都係咁撥。"),
                TutorialPage299(emoji: "🤏", title: "🤏 兩指放大縮小",
                    body: "兩隻手指喺月曆上面張開放大、捏埋縮小，可以喺今年、今月、今日之間切換。"),
                TutorialPage299(emoji: "🧰", title: "🗓️ 設定排班循環",
                    body: "排班預設關閉。需要排班先撳左上角工具箱 → 排班設定，開啟之後 set 好開始日期同循環序列，成個月班表自動排好。仲可以加單獨排班，例如 AL。"),
                TutorialPage299(emoji: "📅", title: "📅 每日四模組",
                    body: "撳隨便一日試下：開出嚟嗰頁由上而下有事件、日記、記數、紀念日四個模組，一頁搞掂嗰日所有嘢。"),
                TutorialPage299(emoji: "🧮", title: "🧮 記數",
                    body: "記數可以邊計邊記，開支列表睇每日總結同成個月統計。"),
                TutorialPage299(emoji: "📓", title: "📓 日記",
                    body: "撳主頁標籤條「日記」就可以寫低嗰日發生咩事，仲可以加相片，之後隨時翻睇。"),
            ]
        case .cloud:
            return [TutorialPage299(
                emoji: "☁️", title: "歡迎嚟到設定！",
                body: "第一件事建議你啟動雲端同步：\n將排班、事件、日記同記數備份去你自己嘅 Google Drive 或者 Dropbox。\n換手機、唔見手機或者刪咗 App，都可以還原返，唔驚唔見資料。\n\n撳下面「☁️ 去雲端同步」，我帶你去連接。")]
        case .shift:
            // Android 排班教學 3 步，第三步 iOS 係撳「套用」
            return [
                TutorialPage299(emoji: "🗓️", title: "第一步：循環序列",
                    body: "順序講一次今個月嘅更份。\n由1號開始，逐日講到月尾嗰日，\n將每一日返咩班順序寫入「循環序列」框，\n用逗號分隔，例如：\n早,早,中,中,夜,夜,休,休……一直寫到月尾嗰日。"),
                TutorialPage299(emoji: "📅", title: "第二步：開始日期",
                    body: "開始日期揀返今個月1號。\n撳「循環開始日期」揀1號，\n咁序列第一日就對正1號。"),
                TutorialPage299(emoji: "✅", title: "第三步：套用",
                    body: "檢查一次序列同開始日期，\n然後撳序列框隔籬嘅「套用」。\n套用完成個班表就會自動排好，之後月份會跟住循環落去。"),
            ]
        case .tag:
            return [TutorialPage299(
                emoji: "🏷️", title: "排班標籤",
                body: "排班設定好喇！主頁標籤條嗰行就係排班標籤。撳任意一個標籤，嗰種班嘅日子會即刻突顯出嚟，其他日子會淡出，搵邊日返邊種班一目了然。再撳一次同一個標籤就可以取消突顯。\n\n👆 而家撳上面任意一個標籤（要撳一次先完成教學）")]
        case .search:
            // iOS 搜尋冇記數，文字跟返 iOS 實況
            return [TutorialPage299(
                emoji: "🔍", title: "搜尋",
                body: "🔍 呢度係搜尋：打字即刻搵到事件、日記同紀念日，唔使逐日碌月曆。\n\n例如打「生日」搵生日事件、打日記入面寫過嘅字都搵到。撳搜尋結果就會跳去嗰一日。")]
        case .voice:
            // iOS 語音係打字／鍵盤聽寫，唔係 Android 嗰種即講即辨識
            return [
                TutorialPage299(emoji: "🗣️", title: "依個好重要，一定要識！",
                    body: "🗣️ 呢個係語音加嘢。撳主頁「本月事務」標題列個🗣️掣入去，可以打字，或者撳鍵盤個咪聽寫講一句。"),
                TutorialPage299(emoji: "🎙️", title: "講一句就記低",
                    body: "跟住講一句：「食飯用咗100蚊」\n再撳「解析」，就會自動幫你填好記數表，檢查啱先撳「✓ 確認儲存」。事件同紀念日都係咁講就得。"),
            ]
        }
    }
}


// v303 教學錨點:目標掣用preference key報返自己實際global frame,
// 箭咀/紅圈跟frame畫,唔再估畫面比例(估偏一格:記數指去日記)。
struct TutorialAnchorKey303: PreferenceKey {
    static var defaultValue: [String: CGRect] { [:] }
    static func reduce(value: inout [String: CGRect],
                       nextValue: () -> [String: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}
extension View {
    func tutorialAnchor303(_ id: String) -> some View {
        background(GeometryReader { geo in
            Color.clear.preference(key: TutorialAnchorKey303.self,
                                   value: [id: geo.frame(in: .global)])
        })
    }
}

// v303 語音教學朗讀:廣東話zh-HK優先,冇就zh-TW/zh-CN/預設。
// .playback類別唔受靜音掣影響(教學要出聲),duckOthers壓低其他聲;
// 停嗰陣deactivate俾返其他app。淨語音教學用,其他教學唔讀。
// 唔加@MainActor:淨喺UI主線程叫,避actor隔離編譯嫌疑(v300教訓)
final class TutorialSpeaker303: ObservableObject {
    private let synth = AVSpeechSynthesizer()
    func speak303(_ raw: String) {
        stop303()
        var text = ""
        for scalar in raw.unicodeScalars
        where !scalar.properties.isEmojiPresentation {
            text.unicodeScalars.append(scalar)
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio,
                                 options: [.duckOthers])
        try? session.setActive(true)
        let utter = AVSpeechUtterance(string: text)
        utter.voice = AVSpeechSynthesisVoice(language: "zh-HK")
            ?? AVSpeechSynthesisVoice(language: "zh-TW")
            ?? AVSpeechSynthesisVoice(language: "zh-CN")
        utter.rate = 0.48
        synth.speak(utter)
    }
    func stop303() {
        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
        try? AVAudioSession.sharedInstance()
            .setActive(false, options: [.notifyOthersOnDeactivation])
    }
}

/// 教學浮窗：畫面中間半透明卡（跟 Android），後面頁面暗住照睇到。
/// primaryTitle 係最後一頁個掣（開始使用／去雲端同步／完成教學…），
/// allowSkip 控制有冇「跳過教學」，showDontShow 控制「以後不再顯示」。
struct TutorialCard299: View {
    let kind: TutorialKind299
    var primaryTitle: String = "開始使用"
    var allowSkip: Bool = false
    var showDontShow: Bool = false
    var onFinish: (_ dontShowAgain: Bool) -> Void
    var onSkip: (() -> Void)? = nil
    // v303 目標掣實際frame(錨點收集),冇就箭咀用返舊估算位
    var frames303: [String: CGRect] = [:]

    @StateObject private var speaker303 = TutorialSpeaker303()
    @State private var page = 0
    @State private var dontShowAgain = true

    private var pages: [TutorialPage299] { TutorialContent299.pages(for: kind) }

    var body: some View {
        ZStack {
            // v303 遮罩淨視覺暗住、觸控穿透:左右撥換月/撳月曆日子/
            // 撳排班標籤都做到,淨教學卡同掣食觸控(跟Android浮窗)
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            // v300 箭咀指住嗰頁講緊嘅掣/位置(跟Android黑箭咀),
            // v303 跟目標實際frame+紅圈,唔遮目標、唔阻觸控
            TutorialArrows300(kind: kind, page: page, frames303: frames303)
                .allowsHitTesting(false)
            VStack(spacing: 14) {
                Text(kind.cardTitle)
                    .font(.subheadline).bold()
                    .foregroundColor(.white.opacity(0.85))
                Text(pages[page].emoji).font(.system(size: 44))
                Text(pages[page].title)
                    .font(.title3).bold()
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                Text(pages[page].body)
                    .font(.body)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if kind == .voice {
                    Button("🔊 重播") { speakPage303() }
                        .buttonStyle(TutorialButton299(filled: false))
                }
                if pages.count > 1 {
                    Text(pages.indices.map { $0 == page ? "●" : "○" }
                        .joined(separator: "  "))
                        .font(.caption).foregroundColor(.white.opacity(0.85))
                }
                if showDontShow {
                    Toggle("以後不再顯示", isOn: $dontShowAgain)
                        .font(.subheadline)
                        .foregroundColor(.white)
                        .tint(.green)
                }
                HStack(spacing: 12) {
                    if page > 0 {
                        Button("上一步") { speaker303.stop303(); page -= 1 }
                            .buttonStyle(TutorialButton299(filled: false))
                    }
                    if allowSkip {
                        Button("跳過教學") { speaker303.stop303(); (onSkip ?? { onFinish(true) })() }
                            .buttonStyle(TutorialButton299(filled: false))
                    }
                    Spacer(minLength: 0)
                    if page < pages.count - 1 {
                        Button("下一步") { speaker303.stop303(); page += 1 }
                            .buttonStyle(TutorialButton299(filled: true))
                    } else {
                        Button(primaryTitle) { speaker303.stop303(); onFinish(dontShowAgain) }
                            .buttonStyle(TutorialButton299(filled: true))
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: 420)
            .background(Color(red: 18 / 255, green: 24 / 255, blue: 42 / 255)
                .opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 12, x: 0, y: 6)
            .padding(.horizontal, 18)
        }
        .onAppear { if kind == .voice { speakPage303() } }
        .onChange(of: page) { _ in
            if kind == .voice { speakPage303() }
        }
        .onDisappear { speaker303.stop303() }
    }
    private func speakPage303() {
        speaker303.speak303(pages[page].title + "。" + pages[page].body)
    }
}

private struct TutorialButton299: ButtonStyle {
    let filled: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(filled ? .white : .white.opacity(0.9))
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(filled ? Color.red : Color.white.opacity(0.18))
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// v303 教學箭咀:綁目標實際frame(錨點preference),加紅圈圈住目標;
/// frame攞唔到先用返v300估算比例位(報告會明講邊支係估算)。
/// 黑箭咀白底圓,輕跳動畫,跟Android。
enum TutorialArrowPlace303 {
    case auto          // 目標喺上半版:箭咀喺目標下面指上;下半版:上面指落
    case leftMid       // frame左邊中間(左右撥)
    case rightMid      // frame右邊中間
    case topInside     // frame頂部入面置中指落(月曆格/搜尋清單頂)
    case cornerTL, cornerTR, cornerBL, cornerBR // 捏合四角
}
struct TutorialArrowSpec300 {
    let symbol: String          // 估算位/固定方向用;auto跟位置定
    let x: CGFloat              // 估算比例(冇frame先用)
    let y: CGFloat
    let bounceX: CGFloat
    let bounceY: CGFloat
    var targets303: [String] = []   // 錨點id,順序揀第一個有frame嘅
    var ring303: Bool = false       // 紅圈圈住目標frame
    var place303: TutorialArrowPlace303 = .auto
}

enum TutorialArrowsSpec300 {
    static func specs(kind: TutorialKind299, page: Int) -> [TutorialArrowSpec300] {
        func a(_ s: String, _ x: CGFloat, _ y: CGFloat,
               _ bx: CGFloat = 0, _ by: CGFloat = -8,
               targets: [String] = [], ring: Bool = false,
               place: TutorialArrowPlace303 = .auto) -> TutorialArrowSpec300 {
            TutorialArrowSpec300(symbol: s, x: x, y: y, bounceX: bx, bounceY: by,
                                 targets303: targets, ring303: ring,
                                 place303: place)
        }
        switch kind {
        case .language:
            // 語言Picker行(手冊跳頁先有frame;首次揀語言畫面冇卡)
            return [a("arrow.down", 0.5, 0.30, 0, 8,
                      targets: ["languageOptions"])]
        case .home:
            switch page {
            case 0: return [a("arrow.left", 0.08, 0.42, -8, 0,
                              targets: ["calendarGrid"], place: .leftMid),
                            a("arrow.right", 0.92, 0.42, 8, 0,
                              targets: ["calendarGrid"], place: .rightMid)]
            case 1: return [a("arrow.up.left", 0.12, 0.30, -6, -6,
                              targets: ["calendarGrid"], place: .cornerTL),
                            a("arrow.up.right", 0.88, 0.30, 6, -6,
                              targets: ["calendarGrid"], place: .cornerTR),
                            a("arrow.down.left", 0.12, 0.64, -6, 6,
                              targets: ["calendarGrid"], place: .cornerBL),
                            a("arrow.down.right", 0.88, 0.64, 6, 6,
                              targets: ["calendarGrid"], place: .cornerBR)]
            case 2: return [a("arrow.up", 0.10, 0.17,
                              targets: ["toolbox"], ring: true)]
            case 3: return [a("arrow.down", 0.5, 0.28, 0, 8,
                              targets: ["calendarGrid"], place: .topInside)]
            case 4: return [a("arrow.up", 0.70, 0.19,
                              targets: ["moneyTab"], ring: true)]
            default: return [a("arrow.up", 0.84, 0.19,
                               targets: ["diaryTab"], ring: true)]
            }
        case .cloud:
            // 首次教學喺設定主頁指雲端掣;手冊跳頁喺雲端頁指連接區
            return [a("arrow.up", 0.28, 0.24,
                      targets: ["cloudConnect", "cloudEntry"], ring: true)]
        case .shift:
            switch page {
            case 0: return [a("arrow.down", 0.5, 0.34, 0, 8,
                              targets: ["shiftSequence"], ring: true)]
            case 1: return [a("arrow.down", 0.5, 0.46, 0, 8,
                              targets: ["shiftStart"], ring: true)]
            default: return [a("arrow.down", 0.82, 0.34, 0, 8,
                               targets: ["shiftApply"], ring: true)]
            }
        case .tag:
            return [a("arrow.up", 0.24, 0.19,
                      targets: ["shiftTags"], ring: true)]
        case .search:
            // 首次教學喺主頁指🔍掣;手冊喺搜尋頁,系統searchable欄
            // 攞唔到frame,錨清單頂部(searchList)指落去
            return [a("arrow.up", 0.5, 0.15,
                      targets: ["searchList", "searchBtn"], ring: true)]
        case .voice:
            // 第2頁講解析掣,但教學卡喺主頁出,解析掣未入語音頁
            // 唔存在,攞唔到frame,嗰支保留估算位(報告明講)
            return page == 0
                ? [a("arrow.down", 0.68, 0.70, 0, 8,
                     targets: ["voiceBtn"], ring: true)]
                : [a("arrow.down", 0.5, 0.38, 0, 8)]
        }
    }
}

struct TutorialArrows300: View {
    let kind: TutorialKind299
    let page: Int
    var frames303: [String: CGRect] = [:]
    private var specs301: [TutorialArrowSpec300] {
        TutorialArrowsSpec300.specs(kind: kind, page: page)
    }
    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            ForEach(specs301.indices, id: \.self) { i in
                arrowView303(specs301[i], geo: geo, origin: origin)
            }
        }
        .ignoresSafeArea()
    }
    @ViewBuilder
    private func arrowView303(_ spec: TutorialArrowSpec300,
                              geo: GeometryProxy,
                              origin: CGPoint) -> some View {
        let frame = spec.targets303.compactMap { frames303[$0] }.first
        if let frame {
            // global frame轉返卡座標
            let r = CGRect(x: frame.minX - origin.x,
                           y: frame.minY - origin.y,
                           width: frame.width, height: frame.height)
            ZStack {
                if spec.ring303 && r.height <= 220 {
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.red, lineWidth: 3)
                        .frame(width: r.width + 8, height: r.height + 8)
                        .position(x: r.midX, y: r.midY)
                }
                TutorialArrow300(symbol: symbol303(spec, rect: r, geo: geo),
                                 bounceX: bounce303(spec, rect: r, geo: geo).x,
                                 bounceY: bounce303(spec, rect: r, geo: geo).y)
                    .position(pos303(spec, rect: r, geo: geo))
            }
        } else {
            TutorialArrow300(symbol: spec.symbol,
                             bounceX: spec.bounceX, bounceY: spec.bounceY)
                .position(x: geo.size.width * spec.x,
                          y: geo.size.height * spec.y)
        }
    }
    private func below303(_ r: CGRect, geo: GeometryProxy) -> Bool {
        r.midY < geo.size.height * 0.38
    }
    // 大frame(搜尋清單成版)auto改指頂部入面,唔好箭咀飛去版外
    private func tallAuto303(_ spec: TutorialArrowSpec300,
                             rect r: CGRect) -> Bool {
        spec.place303 == .auto && r.height > 220
    }
    private func symbol303(_ spec: TutorialArrowSpec300, rect r: CGRect,
                           geo: GeometryProxy) -> String {
        if tallAuto303(spec, rect: r) { return "arrow.down" }
        switch spec.place303 {
        case .auto: return below303(r, geo: geo) ? "arrow.up" : "arrow.down"
        case .topInside: return "arrow.down"
        default: return spec.symbol
        }
    }
    private func bounce303(_ spec: TutorialArrowSpec300, rect r: CGRect,
                           geo: GeometryProxy) -> CGPoint {
        if tallAuto303(spec, rect: r) { return CGPoint(x: 0, y: 8) }
        switch spec.place303 {
        case .auto:
            return CGPoint(x: 0, y: below303(r, geo: geo) ? -8 : 8)
        case .topInside:
            return CGPoint(x: 0, y: 8)
        default:
            return CGPoint(x: spec.bounceX, y: spec.bounceY)
        }
    }
    private func pos303(_ spec: TutorialArrowSpec300, rect r: CGRect,
                        geo: GeometryProxy) -> CGPoint {
        if tallAuto303(spec, rect: r) {
            return CGPoint(x: r.midX, y: r.minY + 26)
        }
        switch spec.place303 {
        case .auto:
            return CGPoint(x: r.midX,
                           y: below303(r, geo: geo) ? r.maxY + 30 : r.minY - 30)
        case .leftMid:
            return CGPoint(x: r.minX + 26, y: r.midY)
        case .rightMid:
            return CGPoint(x: r.maxX - 26, y: r.midY)
        case .topInside:
            return CGPoint(x: r.midX, y: r.minY + 26)
        case .cornerTL:
            return CGPoint(x: r.minX + 30, y: r.minY + 30)
        case .cornerTR:
            return CGPoint(x: r.maxX - 30, y: r.minY + 30)
        case .cornerBL:
            return CGPoint(x: r.minX + 30, y: r.maxY - 30)
        case .cornerBR:
            return CGPoint(x: r.maxX - 30, y: r.maxY - 30)
        }
    }
}

private struct TutorialArrow300: View {
    let symbol: String
    let bounceX: CGFloat
    let bounceY: CGFloat
    @State private var bounce = false
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 26, weight: .black))
            .foregroundColor(.black)
            .padding(9)
            .background(Color.white.opacity(0.9))
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.35), radius: 3, x: 0, y: 2)
            .offset(x: bounce ? bounceX : 0,
                    y: bounce ? bounceY : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.55)
                    .repeatForever(autoreverses: true)) { bounce = true }
            }
    }
}

/// v300 手冊跳頁：先入嗰套教學講緊嗰頁，教學卡+箭咀喺嗰頁上面出，
/// 睇完/跳過 pop 返手冊揀單。唔再留喺揀教學畫面教。
struct ManualTutorialDest300<Content: View>: View {
    let kind: TutorialKind299
    let content: Content
    @Environment(\.dismiss) private var dismiss
    @State private var showCard = false
    @State private var frames303: [String: CGRect] = [:]

    // v301 明寫init,content即刻砌好存值,唔存closure
    // (存closure會撞actor隔離/Sendable檢查,v300編譯失敗嫌疑之一)
    init(kind: TutorialKind299, @ViewBuilder content: () -> Content) {
        self.kind = kind
        self.content = content()
    }

    var body: some View {
        ZStack {
            content
            if showCard {
                TutorialCard299(kind: kind, primaryTitle: "完成",
                                allowSkip: true,
                                onFinish: { _ in dismiss() },
                                onSkip: { dismiss() },
                                frames303: frames303)
                    .zIndex(30)
            }
        }
        .onPreferenceChange(TutorialAnchorKey303.self) { frames303 = $0 }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                showCard = true
            }
        }
    }
}
