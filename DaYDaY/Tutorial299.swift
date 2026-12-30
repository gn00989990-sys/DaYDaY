import SwiftUI

// v299 新手教學（跟 Android 版全套逐個首次觸發，唔一次過彈晒）：
// 揀語言＋UI 大小首次開 App 已有（DaYDaYApp.swift），呢度補返
// 主頁 6 頁、語音、設定雲端、排班 3 步、排班標籤、搜尋，
// 同設定入面「🎓 新手教學手冊」重溫入口。
// 文字跟 Android 原文，iOS 冇／唔同嘅功能改返 iOS 實況：
// 語音 iOS 係打字／鍵盤聽寫、搜尋 iOS 冇記數、排班 iOS 撳「套用」
// 唔係「儲存排班設定」、記數頁冇預購清單就唔教預購。
// 舊用戶（更新前已揀語言）第一次開 v299 會一次過當全部睇咗，
// 唔會突然彈返晒出嚟；淨係新安裝先自動逐個出。

enum TutorialKind299: String, CaseIterable, Identifiable {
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
    private static let defaults = UserDefaults.standard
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

    @State private var page = 0
    @State private var dontShowAgain = true

    private var pages: [TutorialPage299] { TutorialContent299.pages(for: kind) }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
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
                        Button("上一步") { page -= 1 }
                            .buttonStyle(TutorialButton299(filled: false))
                    }
                    if allowSkip {
                        Button("跳過教學") { (onSkip ?? { onFinish(true) })() }
                            .buttonStyle(TutorialButton299(filled: false))
                    }
                    Spacer(minLength: 0)
                    if page < pages.count - 1 {
                        Button("下一步") { page += 1 }
                            .buttonStyle(TutorialButton299(filled: true))
                    } else {
                        Button(primaryTitle) { onFinish(dontShowAgain) }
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

/// 設定入面「🎓 新手教學手冊」：逐套揀嚟重溫，唔影響已睇標記。
struct TutorialManual299: View {
    @State private var replay: TutorialKind299? = nil

    var body: some View {
        ZStack {
            List {
                Section {
                    Text("邊度唔明就撳邊個教學重睇一次，唔會影響你嘅資料。")
                        .font(.subheadline).foregroundColor(.secondary)
                }
                Section {
                    ForEach(TutorialKind299.allCases) { kind in
                        Button(kind.manualLabel) { replay = kind }
                            .foregroundColor(.primary)
                    }
                }
            }
            if let kind = replay {
                TutorialCard299(kind: kind, primaryTitle: "完成",
                                allowSkip: true,
                                onFinish: { _ in replay = nil },
                                onSkip: { replay = nil })
                    .zIndex(10)
            }
        }
        .navigationTitle("🎓 新手教學手冊")
        .navigationBarTitleDisplayMode(.inline)
    }
}
