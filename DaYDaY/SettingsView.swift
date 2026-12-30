import SwiftUI
import UIKit
import UniformTypeIdentifiers
import CryptoKit
import PhotosUI
import EventKit

/// DaYDaY iOS settings. v1-289: 推薦接 Android 同一 Firebase 後台
/// （Referral.swift）、逐頁背景跟 Android。StoreKit 購買未接駁。
/// Cloud sync UI calls CloudSync (untested on device).
struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss288
    @State private var sequenceText: String = ""
    @State private var exportURL: URL? = nil
    @State private var importing = false
    @State private var message: String? = nil
    @State private var feedbackCategory = "功能建議"
    @State private var feedbackText = ""
    @State private var feedbackContact = ""
    @State private var sending = false
    // Developer panel (tap 🧰 toolbox 5 times)
    @State private var devTapCount = 0
    @State private var showDevPIN = false
    @State private var showDevPanel = false
    // Fake test-mode ad box on settings entry
    @State private var showFakeAd = false
    @AppStorage("dayday.testAdRemoved") private var testAdRemoved = false
    @AppStorage("dayday.fakeAdLastShown") private var fakeAdLastShown = 0.0
    @State private var cloudBusy = false
    @State private var cloudRefresh = 0
    @State private var confirmDisconnect291: CloudProvider? = nil // v1-291 中斷二次確認
    @State private var showTestModeInfo = false
    // v299 新手教學:首次入設定雲端教學/首次排班教學/手冊重溫
    @State private var showCloudTut299 = false
    @State private var showShiftTut299 = false
    @State private var goCloud299 = false
    @State private var goShift299 = false
    @State private var cloudTutShownThisSession299 = false
    // v300 手冊跳頁/睇完返手冊
    // v302 唔再用navigationDestination(item:)(v300/v301兩次
    // SwiftCompile都喺嗰度附近失敗),改跟goCloud299嘅
    // isPresented Bool寫法,三個目的地各一個Bool。
    @State private var goManualLanguage302 = false
    @State private var goManualCloud302 = false
    @State private var goManualShift302 = false
    @State private var goManual300 = false
    // v303 教學箭咀錨點frame(雲端掣/語言/排班框)
    @State private var tutorialFrames303: [String: CGRect] = [:]
    @State private var shiftFrames303: [String: CGRect] = [:]

    private let presetTrios: [[String]] = [
        ["#4F46E5", "#E0E7FF", "#FFFFFF"],
        ["#0E9594", "#CCFBF1", "#F0FDF9"],
        ["#E11D48", "#FFE4E6", "#FFF1F2"],
        ["#F59E0B", "#FEF3C7", "#FFFBEB"],
        ["#16A34A", "#DCFCE7", "#F0FDF4"],
        ["#111827", "#E5E7EB", "#F9FAFB"],
    ]

    var body: some View {
        NavigationStack {
            // v1-288 設定跟足Android版面:彩色圓角掣一列列,
            // 次序顏色盡跟Android截圖,背景跟主頁背景圖。
            // iOS冇嘅功能唔扮有:小工具(Android專用)冇放。
            // v299 新手教學手冊加返(🎓掣喺意見收集上面)。
            ZStack {
                PageBackgroundView(page: .settings)
                ScrollView {
                    VStack(spacing: 12) {
                        header288
                        HStack(spacing: 12) {
                            settingsButton288("☁️ 雲端同步", colors: ["#F9A8B8", "#F4728C"]) {
                                List { cloudSection287 }.homeList288()
                                    .navigationTitle("☁️ 雲端同步")
                            }
                            .tutorialAnchor303("cloudEntry")
                            settingsButton288("💾 備份 / 還原", colors: ["#FBCFE8", "#F9A8D4"]) {
                                List { backupSection287 }.homeList288()
                                    .navigationTitle("💾 備份 / 還原")
                            }
                        }
                        settingsButton288("🎨 主題", colors: ["#FDE68A", "#F59E0B"]) {
                            List { themeSection }.homeList288()
                                .navigationTitle("🎨 主題")
                        }
                        settingsButton288("🖼️ 背景 · \(bgStatusLabel288(.home))",
                            colors: ["#FEF9C3", "#FDE047"]) {
                            BackgroundHubView()
                        }
                        HStack(spacing: 12) {
                            settingsButton288("🗓️ 排班設定", colors: ["#DCFCE7", "#86EFAC"]) {
                                shiftSettingsPage299
                            }
                            Button {
                                let turningOn = !store.data.settings.shiftEnabled
                                store.data.settings.shiftEnabled.toggle()
                                // v299 第一次開啟排班直接入排班設定彈教學(跟Android)
                                if turningOn && !TutorialStore299.isSeen(.shift) {
                                    goShift299 = true
                                }
                            } label: {
                                Text(store.data.settings.shiftEnabled ? "關閉" : "開啟")
                                    .bold().foregroundColor(.red)
                                    .padding(.horizontal, 18).padding(.vertical, 14)
                                    .background(Color(.systemBackground).opacity(0.85))
                                    .clipShape(RoundedRectangle(cornerRadius: 22))
                            }
                            .buttonStyle(.plain)
                        }
                        settingsButton288("🎨 頁面設定", colors: ["#BBF7D0", "#4ADE80"]) {
                            List { pageSection }.homeList288()
                                .navigationTitle("🎨 頁面設定")
                        }
                        // v1-288 假期節日扔返出主頁獨立掣,跟Android次序
                        // 放頁面設定下面,撳入先揀地區種類
                        settingsButton288(holidayLabel288, colors: ["#A7F3D0", "#34D399"]) {
                            HolidaySettingsView()
                        }
                        // v1-291 放大縮細靈敏度(用戶指定位置:假期下面、多語言上面)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("🤏 放大縮細靈敏度").bold()
                                Spacer()
                                Text("\(Int((store.data.settings.pinchSensitivity291 * 100).rounded()))%")
                                    .bold().foregroundColor(Color(hex: "#134E4A"))
                                Button("重置") { store.data.settings.pinchSensitivity291 = 1 }
                                    .font(.caption)
                            }
                            Slider(value: $store.data.settings.pinchSensitivity291,
                                   in: 0.5...2.0, step: 0.05)
                            Text("100% 係原本觸感；調高輕輕縮就轉月曆／年曆，調低要縮多啲先轉，唔易誤觸。調完返月曆即刻試縮放。")
                                .font(.caption).foregroundColor(Color(hex: "#134E4A").opacity(0.75))
                        }
                        .padding(.horizontal, 16).padding(.vertical, 12)
                        .foregroundColor(Color(hex: "#1F2937"))
                        // v1-292 用戶:俾隻顏色佢。青藍色夾喺假期綠同多語言藍之間
                        .background(LinearGradient(
                            colors: [Color(hex: "#99F6E4"), Color(hex: "#38BDF8")],
                            startPoint: .top, endPoint: .bottom).opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        settingsButton288(languageLabel288, colors: ["#BFDBFE", "#60A5FA"]) {
                            List { languageSection288 }.homeList288()
                                .navigationTitle("🌐 多語言")
                        }
                        settingsButton288("🔒 App鎖 · \(store.data.settings.appLockEnabled ? "開" : "關")",
                            colors: ["#E9D5FF", "#C084FC"]) {
                            List { pageSection }.homeList288()
                                .navigationTitle("🎨 頁面設定")
                        }
                        settingsButton288("🎓 新手教學手冊", colors: ["#FEF3C7", "#FBBF24"]) {
                            manual300View
                        }
                        settingsButton288("💬 意見收集", colors: ["#FBCFE8", "#F472B6"]) {
                            List { feedbackSection287 }.homeList288()
                                .navigationTitle("💬 意見收集")
                        }
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("關於").bold()
                                Text("現在使用版本 1.303").foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("返回主頁") { dismiss288() }
                                .bold().foregroundColor(store.pageInk295(for: .settings))
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
            }
            .onPreferenceChange(TutorialAnchorKey303.self) {
                tutorialFrames303 = $0
            }
            // v299 首次入設定彈雲端教學(同一次開App只彈一次,跟Android)
            .overlay {
                if showCloudTut299 {
                    TutorialCard299(kind: .cloud, primaryTitle: "☁️ 去雲端同步",
                                    allowSkip: true,
                                    onFinish: { _ in
                                        showCloudTut299 = false
                                        TutorialStore299.markSeen(.cloud)
                                        goCloud299 = true
                                    },
                                    onSkip: {
                                        showCloudTut299 = false
                                        TutorialStore299.markSeen(.cloud)
                                    },
                                    frames303: tutorialFrames303)
                    .zIndex(30)
                }
            }
            .navigationDestination(isPresented: $goCloud299) {
                List { cloudSection287 }.homeList288()
                    .navigationTitle("☁️ 雲端同步")
            }
            .navigationDestination(isPresented: $goShift299) {
                shiftSettingsPage299
            }
            // v300 手冊跳去主頁/搜尋睇完,返嚟直接入返手冊揀單
            .navigationDestination(isPresented: $goManual300) {
                manual300View
            }
            .navigationTitle("🧰 \(store.t("settings"))")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                sequenceText = store.data.settings.sequence.joined(separator: ",")
                maybeShowFakeAd()
                if ManualTut300.returnToManual {
                    ManualTut300.returnToManual = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        goManual300 = true
                    }
                } else if !TutorialStore299.isSeen(.cloud)
                    && !cloudTutShownThisSession299 {
                    cloudTutShownThisSession299 = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        if !showFakeAd {
                            showCloudTut299 = true
                        } else {
                            cloudTutShownThisSession299 = false
                        }
                    }
                }
            }
            .sheet(isPresented: $showFakeAd) { fakeAdSheet }
            // v300 入咗模擬新用戶:閂設定版,等揀語言畫面出嚟
            .onReceive(NotificationCenter.default.publisher(
                for: Sim300.enteredNotification)) { _ in
                // v301 onReceive closure唔保證MainActor隔離,明寫assumeIsolated
                MainActor.assumeIsolated { dismiss288() }
            }
            .alert("🚫 測試模式免費刪廣告中", isPresented: $showTestModeInfo) {
                Button("知道") {}
            } message: {
                Text("你而家用緊［測試模式免費］刪除廣告，唔係付費購買。正式上架後廣告會回復，到時可以付費永久移除，或者推薦集齊 10 位免費。")
            }
            .sheet(isPresented: $showDevPIN) {
                DevPINView { showDevPanel = true }
                    .environmentObject(store)
            }
            .sheet(isPresented: $showDevPanel) {
                DeveloperPanelView()
                    .environmentObject(store)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let okAccess = url.startAccessingSecurityScopedResource()
                    defer { if okAccess { url.stopAccessingSecurityScopedResource() } }
                    if let raw = try? Data(contentsOf: url), store.importData(raw) {
                        message = "還原成功"
                    } else { message = "匯入失敗：檔案唔啱" }
                case .failure:
                    message = "匯入取消／失敗"
                }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("好") { message = nil }
            }
        }
    }

    // v300 新手教學手冊:撳邊套先跳去嗰套講緊嗰頁再出卡+箭咀,
    // 睇完返手冊揀單。語言/雲端/排班喺設定入面跳,
    // 主頁/語音/標籤/搜尋閂設定返主頁出,搜尋入搜尋頁出。
    private var manual300View: some View {
        List {
            Section {
                Text("邊度唔明就撳邊個教學重睇一次，會帶你去嗰一頁睇，唔會影響你嘅資料。")
                    .font(.subheadline).foregroundColor(.secondary)
            }
            Section {
                ForEach(TutorialKind299.allCases) { kind in
                    Button(kind.manualLabel) {
                        switch kind {
                        case .language:
                            goManualLanguage302 = true
                        case .cloud:
                            goManualCloud302 = true
                        case .shift:
                            ManualTut300.suppressShiftCard = true
                            goManualShift302 = true
                        case .home, .voice, .tag, .search:
                            ManualTut300.pending = kind
                            ManualTut300.returnToManual = true
                            dismiss288()
                        }
                    }
                    .foregroundColor(.primary)
                }
            }
        }
        .navigationTitle("🎓 新手教學手冊")
        .navigationBarTitleDisplayMode(.inline)
        // v302 三個目的地inline寫,跟body入面goCloud299/goShift299
        // 同一模式(v299編譯成功過嘅寫法),唔經普通函數/AnyView。
        .navigationDestination(isPresented: $goManualLanguage302) {
            ManualTutorialDest300(kind: .language) {
                List { languageSection288 }.homeList288()
                    .navigationTitle("🌐 多語言")
            }
        }
        .navigationDestination(isPresented: $goManualCloud302) {
            ManualTutorialDest300(kind: .cloud) {
                List { cloudSection287 }.homeList288()
                    .navigationTitle("☁️ 雲端同步")
            }
        }
        .navigationDestination(isPresented: $goManualShift302) {
            ManualTutorialDest300(kind: .shift) {
                shiftSettingsPage299
            }
            .onDisappear { ManualTut300.suppressShiftCard = false }
        }
    }

    // v299 排班設定頁:首次入彈排班教學3步,完咗返主頁彈標籤教學
    private var shiftSettingsPage299: some View {
        ZStack {
            List { shiftSection; shiftAlarmSection }.homeList288()
                .navigationTitle("🗓️ 排班設定")
            if showShiftTut299 {
                TutorialCard299(kind: .shift, primaryTitle: "完成教學",
                                allowSkip: true,
                                onFinish: { _ in finishShiftTut299() },
                                onSkip: { finishShiftTut299() },
                                frames303: shiftFrames303)
                .zIndex(30)
            }
        }
        .onPreferenceChange(TutorialAnchorKey303.self) {
            shiftFrames303 = $0
        }
        .onAppear {
            if !TutorialStore299.isSeen(.shift)
                && !ManualTut300.suppressShiftCard {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    showShiftTut299 = true
                }
            }
        }
    }
    private func finishShiftTut299() {
        showShiftTut299 = false
        TutorialStore299.markSeen(.shift)
        // set好排班返主頁先彈標籤教學(跟Android pending旗標)
        if !TutorialStore299.isSeen(.tag) {
            TutorialStore299.tagPending299 = true
        }
    }

    // v1-288 Android設定版面:彩色圓角大掣
    private func settingsButton288<Dest: View>(_ label: String, colors: [String],
                                               @ViewBuilder dest: @escaping () -> Dest) -> some View {
        NavigationLink {
            dest()
        } label: {
            Text(label).bold().foregroundColor(Color(hex: "#1F2937"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18).padding(.vertical, 16)
                .background(LinearGradient(
                    colors: colors.map { Color(hex: $0) },
                    startPoint: .top, endPoint: .bottom).opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
    private var header288: some View {
        HStack(spacing: 10) {
            Text("🧰 設定").font(.title2).bold()
                .contentShape(Rectangle())
                .onTapGesture {
                    // 工具箱撳5下開發者面板照舊(以前喺工具箱子頁)
                    devTapCount += 1
                    if devTapCount >= 5 { devTapCount = 0; showDevPIN = true }
                }
            NavigationLink {
                ReferralView()
            } label: {
                Text("🎁\n推薦").font(.caption).bold().multilineTextAlignment(.center)
                    .foregroundColor(.orange)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color(.systemBackground).opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain)
            NavigationLink {
                List { toolboxHeader; supportSection }.homeList288()
                    .navigationTitle("❤️ 支持開發者")
            } label: {
                Text("💰\n支持開發者").font(.caption).bold().multilineTextAlignment(.center)
                    .foregroundColor(.pink)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color(.systemBackground).opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain)
            Spacer()
            if store.data.settings.testModeFree && !store.adsRemovedEffective {
                Button { showTestModeInfo = true } label: {
                    Text("測試模式\n免費刪廣告中").font(.caption).bold()
                        .multilineTextAlignment(.center)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Color.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
    }
    private var holidayLabel288: String {
        let info = store.holidayCountryInfo
        var mode = ""
        if store.data.settings.holidayCountry == "HK" {
            mode = store.data.settings.holidayMode == 2 ? " · 勞工假期"
                : (store.data.settings.holidayMode == 1 ? " · 公眾假期" : " · 關閉")
        }
        return "🎉 假期節日 · \(info.flag) \(info.name(language: store.data.settings.language))\(mode)"
    }
    private var languageLabel288: String {
        let name = ["yue": "繁體中文（廣東話口語）", "hant": "繁體中文（書面語）",
                    "hans": "简体中文", "en": "English"][store.data.settings.language]
            ?? store.data.settings.language
        return "🌐 多語言 · \(name)"
    }
    private var languageSection288: some View {
        Section("🌐 多語言") {
            Picker("🌐 多語言", selection: $store.data.settings.language) {
                Text("繁體中文（廣東話口語）").tag("yue")
                Text("繁體中文（書面語）").tag("hant")
                Text("简体中文").tag("hans")
                Text("English").tag("en")
            }
            .tutorialAnchor303("languageOptions")
        }
    }


    private var backupSection287: some View {
        Section("備份 / 還原") {
            Button("匯出備份 JSON") { makeExport() }
            if let url = exportURL {
                ShareLink(item: url) { Text("分享備份檔") }
            }
            Button("匯入備份 JSON") { importing = true }
            // v1-292 用戶指定:匯入擺備份/還原入面
            NavigationLink("📥 匯入 iPhone 月曆／其他 App 匯出檔") {
                CalendarImportView292()
            }
        }
    }
    private var cloudSection287: some View {
        Section("☁️ 雲端同步") {
            ForEach(CloudProvider.allCases, id: \.rawValue) { provider in
                cloudRow(provider)
            }
            Text("備份檔 dayday-backup.json，同 Android 互通。重要資料請同時保留本機備份。")
                .font(.caption).foregroundColor(.secondary)
        }
    }
    private var feedbackSection287: some View {
        Section("💬 意見收集") {
            Picker("類別", selection: $feedbackCategory) {
                ForEach(["功能建議", "問題回報", "介面意見", "其他"], id: \.self) { Text($0).tag($0) }
            }
            TextField("寫低你嘅意見", text: $feedbackText, axis: .vertical).lineLimit(3...6)
            TextField("聯絡方法（選填）", text: $feedbackContact)
            Button(sending ? "傳送中…" : "📤 直接傳送意見") { Task { await sendFeedback() } }
                .disabled(sending || feedbackText.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }
    private var aboutSection287: some View {
        Section("關於") {
            Text("DaYDaY 班表月曆 iOS")
            Text("現在使用版本 1.303").foregroundColor(.secondary)
            if store.data.settings.testModeFree {
                Text("🧪 測試模式免費進行中").font(.caption).foregroundColor(.secondary)
            }
        }
    }

    @ViewBuilder private func cloudRow(_ provider: CloudProvider) -> some View {
        let connected = CloudSync.shared.isConnected(provider)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(provider.displayName).bold()
                Spacer()
                Text(connected ? "已連接" : "未連接").foregroundColor(.secondary)
            }
            // v1-291 四粒掣以前逼一行,中斷貼住重新連接,誤撳即刻登出
            // 又冇確認。分兩行:上載/下載一行,重新連接/中斷一行,
            // 中斷要二次確認先真係斷。
            // v1-292 真兇:成行多粒Button喺List入面冇buttonStyle,
            // SwiftUI會成行當一粒掣,撳上載同時觸發重新連接(彈登入)
            // 同中斷(彈確認)。每粒加.borderless先各自反應。
            // 排版跟用戶批:上載/下載一行,重新連接一行,
            // 中斷紅色獨立一行擺最底,間距拉開。
            // v295 自動上傳開關（兩朵雲各自獨立）；閂咗就手動上載
            Toggle("自動上傳", isOn: Binding(
                get: { store.cloudAutoUploadOn295(provider) },
                set: { v in
                    if provider == .googleDrive {
                        store.data.settings.cloudAutoUploadGoogle295 = v
                    } else {
                        store.data.settings.cloudAutoUploadDropbox295 = v
                    }
                }))
                .buttonStyle(.borderless)
            if store.cloudAutoUploadOn295(provider) && connected
                && !store.cloudFirstCheckDone295(provider) {
                Text("首次連接未檢查：為免空資料覆蓋雲端備份，自動上傳暫停。請先手動上載一次，或下載還原雲端備份。")
                    .font(.caption).foregroundColor(.orange)
            }
            VStack(alignment: .leading, spacing: 14) {
                if connected {
                  HStack(spacing: 28) {
                    Button("上載備份") { cloudAction { guard !store.isLocalEmpty295 else { return "本機資料係空，唔上傳，驚覆蓋雲端備份" }; try await CloudSync.shared.uploadBackup(store.exportData() ?? Data(), to: provider); store.markCloudFirstCheckDone295(provider); return "已上載去 \(provider.displayName)" } }
                        .buttonStyle(.borderless).foregroundColor(Color(hex: "#38BDF8")).font(.body.weight(.semibold))
                    Button("下載還原") { cloudAction {
                        CloudSync.shared.beginRestoreGuard287(provider)
                        if let local = store.exportData() {
                            let stamp = Int(Date().timeIntervalSince1970)
                            let url = FileManager.default.urls(
                                for: .documentDirectory, in: .userDomainMask)[0]
                                .appendingPathComponent(
                                    "dayday-before-restore-\(stamp).json")
                            try? local.write(to: url, options: .atomic)
                        }
                        let raw = try await CloudSync.shared.downloadBackup(from: provider)
                        let ok287 = store.importData(raw)
                        if ok287 { store.markCloudFirstCheckDone295(provider) }
                        let still287 = CloudSync.shared.endRestoreGuard287(provider)
                        if ok287 {
                            return still287
                                ? "已由 \(provider.displayName) 還原，連接保留"
                                : "已還原，但連接冇咗，請重新連接（狀態見下面）"
                        }
                        return "下載咗但還原失敗：檔案唔啱，本機資料冇郁"
                    } }
                        .buttonStyle(.borderless).foregroundColor(Color(hex: "#38BDF8")).font(.body.weight(.semibold))
                  }
                  Button("重新連接") { cloudAction { try await CloudSync.shared.connect(provider); return "已重新連接 \(provider.displayName)" } }
                      .buttonStyle(.borderless).foregroundColor(Color(hex: "#38BDF8")).font(.body.weight(.semibold))
                  Button("中斷連接", role: .destructive) { confirmDisconnect291 = provider }
                      .buttonStyle(.borderless)
                      .foregroundColor(.red)
                } else {
                    Button("連接") { cloudAction {
                        try await CloudSync.shared.connect(provider)
                        // v295 首次連接檢查：雲端有備份而本機係空，
                        // 絕不自動上傳覆蓋，要用戶自己揀下載還原
                        if !store.cloudFirstCheckDone295(provider) {
                            if store.isLocalEmpty295 {
                                if (try? await CloudSync.shared.downloadBackup(from: provider)) != nil {
                                    return "已連接 \(provider.displayName)。雲端有備份、本機係空，自動上傳暫停，請撳「下載還原」拎返資料"
                                }
                                store.markCloudFirstCheckDone295(provider)
                            } else {
                                store.markCloudFirstCheckDone295(provider)
                            }
                        }
                        return "已連接 \(provider.displayName)"
                    } }
                        .buttonStyle(.borderless).foregroundColor(Color(hex: "#38BDF8")).font(.body.weight(.semibold))
                }
            }
            .tutorialAnchor303(provider == .googleDrive
                               ? "cloudConnect" : "cloudConnectDropbox")
            .disabled(cloudBusy)
            // v1-288 即時狀態+錯誤碼,影相查邊步斷(唔含token)
            Text("狀態：\(CloudSync.shared.status287(provider))")
                .font(.caption2).foregroundColor(.secondary)
            if !CloudSync.shared.lastError286(provider).isEmpty {
                Text("最近錯誤：\(CloudSync.shared.lastError286(provider))")
                    .font(.caption2).foregroundColor(.red)
            }
        }
        .confirmationDialog("中斷 \(provider.displayName) 連接？",
                            isPresented: Binding(
                                get: { confirmDisconnect291 == provider },
                                set: { if !$0 { confirmDisconnect291 = nil } }),
                            titleVisibility: .visible) {
            Button("中斷連接", role: .destructive) {
                CloudSync.shared.disconnect(provider)
                confirmDisconnect291 = nil
                cloudRefresh += 1
            }
            Button("取消", role: .cancel) { confirmDisconnect291 = nil }
        } message: {
            Text("中斷之後要重新登入先再上載／下載，雲端備份唔會刪。")
        } // v1-277 刪.id(cloudRefresh):identity變會令List行重置彈返未登入位
    }
    private func cloudAction(_ work: @escaping @MainActor () async throws -> String) {
        cloudBusy = true
        Task { @MainActor in
            do { message = try await work() }
            catch CloudSyncError.cancelled { message = "已取消連接，登入狀態保留。" }
            catch {
                // v1-291 失敗唔登出:訊息寫明連接保留,詳細步驟睇狀態行
                message = "\(error.localizedDescription)\n連接保留，冇登出。詳細步驟見雲端狀態行。"
            }
            cloudBusy = false; cloudRefresh += 1
        }
    }

    // MARK: - Toolbox header (tap 5x = developer panel)
    private var toolboxHeader: some View {
        Section {
            HStack {
                Text("🧰 工具箱").font(.headline)
                Spacer()
                Text("DaYDaY v1.303").font(.caption).foregroundColor(.secondary)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                devTapCount += 1
                if devTapCount >= 5 {
                    devTapCount = 0
                    showDevPIN = true
                }
            }
        }
    }

    // MARK: - Shift settings
    private var shiftSection: some View {
        Section("🗓️ 排班設定") {
            // v1-288 「排班顯示」開關+顯示模式收去排班設定頁最底,
            // 頂部唔再顯示;新用戶預設第1種(Models預設1),
            // 舊用戶保留原本選擇,更新唔重置。
            if store.data.settings.shiftEnabled {
                DatePicker("循環開始日期", selection: $store.data.settings.shiftStart,
                           displayedComponents: .date)
                    .tutorialAnchor303("shiftStart")
                HStack {
                    TextField("循環序列（逗號分隔，如 A,P,N,O）", text: $sequenceText)
                    Button("套用") {
                        // v303 教學箭咀錨點喺套用掣
                        let parts = sequenceText.split(whereSeparator: { ",， ".contains($0) })
                            .map { String(String($0).trimmingCharacters(in: .whitespaces).prefix(2)) }
                            .filter { !$0.isEmpty }
                        if !parts.isEmpty { store.data.settings.sequence = parts }
                    }
                    .tutorialAnchor303("shiftApply")
                }
                .tutorialAnchor303("shiftSequence")
                // Only shifts in the sequence are shown; unused default
                // shifts stay hidden. Defaults can be renamed (max 2
                // characters) and recoloured, but not deleted.
                // v1-285 循環重複(A,A,P,P…)唔好重複出班次行:用去重名單
                ForEach(store.allShiftNames.filter { store.data.settings.sequence.contains($0) }, id: \.self) { name in
                    HStack {
                        TextField(name, text: displayNameBinding(name))
                            .frame(width: 72)
                        Text("班").foregroundColor(.secondary)
                        Spacer()
                        ColorPicker("", selection: Binding(
                            get: { store.shiftColor(name) },
                            set: { store.data.settings.shiftColors[name] = $0.hexString }))
                            .labelsHidden()
                    }
                }
                Text("改顯示名最多 2 字，清空即回復原名；預設班次唔可以刪除。未用嘅預設班次唔會顯示。")
                    .font(.caption).foregroundColor(.secondary)
                VStack(alignment: .leading) {
                    HStack {
                        Text("排班透明度")
                        Spacer()
                        Text("\(Int((store.data.settings.shiftAlpha * 100).rounded()))%").foregroundColor(.secondary)
                        Button("重置") { store.data.settings.shiftAlpha = 0.49 }
                            .font(.caption)
                    }
                    Slider(value: percentBinding(\.shiftAlpha), in: 1...100, step: 1)
                }
                NavigationLink("📌 單獨排班（自訂班次）") { CustomShiftView() }
            }
            // 最底:排班顯示開關+顯示模式揀選
            Toggle("排班顯示", isOn: $store.data.settings.shiftEnabled)
            Picker("👁️ 顯示模式", selection: $store.data.settings.shiftDisplayMode) {
                Text("第一種：圓圈圈住頭一個字").tag(1)
                Text(modeLabel(2, "第二種：成格班次色＋頭一個字")).tag(2)
                Text(modeLabel(3, "第三種：成格班次色，冇字")).tag(3)
                Text("第四種：純排班（大字填滿）").tag(4)
            }
            .onChange(of: store.data.settings.shiftDisplayMode) { mode in
                if (mode == 2 || mode == 3) && !store.data.settings.testModeFree {
                    store.data.settings.shiftDisplayMode = 1
                    message = "🔒 第二／三種顯示模式暫時未開放"
                }
            }
            // v1-288 邊揀邊預覽:同一版即時睇月曆轉變,唔跳出去
            shiftPreview288
        }
    }

    private var shiftPreview288: some View {
        let cal = Calendar.hk
        let now = Date()
        let first = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let offset = (cal.component(.weekday, from: first)
                      - store.data.settings.weekStart + 7) % 7
        let start = first.adding(days: -offset)
        let days = (0..<42).map { start.adding(days: $0) }
        let mode288 = store.data.settings.shiftEnabled
            ? store.data.settings.shiftDisplayMode : 0
        return VStack(alignment: .leading, spacing: 6) {
            Text("即時預覽（\(cal.component(.month, from: now))月）")
                .font(.caption).foregroundColor(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7),
                      spacing: 3) {
                ForEach(days, id: \.self) { day in
                    let shift288 = store.shift(on: day)
                    let inMonth288 = cal.component(.month, from: day)
                        == cal.component(.month, from: now)
                    ZStack {
                        RoundedRectangle(cornerRadius: 5)
                            .fill((mode288 == 2 || mode288 == 3 || mode288 == 4)
                                  && !shift288.isEmpty
                                  ? store.shiftColor(shift288)
                                      .opacity(store.data.settings.shiftAlpha)
                                  : Color(hex: store.data.settings.softHex)
                                      .opacity(max(0.35, min(store.data.settings.homeAlpha, 1))))
                        VStack(spacing: 1) {
                            Text("\(cal.component(.day, from: day))")
                                .font(.system(size: 9, weight: .bold))
                                .lineLimit(1).minimumScaleFactor(0.5)
                            if mode288 == 1 && !shift288.isEmpty {
                                Text(store.shiftFirstChar(shift288))
                                    .font(.system(size: 8, weight: .bold))
                                    .frame(width: 15, height: 15)
                                    .background(Circle().fill(
                                        store.shiftColor(shift288)
                                            .opacity(store.data.settings.shiftAlpha)))
                            } else if mode288 == 4 && !shift288.isEmpty {
                                Text(store.shiftLabel(shift288))
                                    .font(.system(size: 11, weight: .heavy))
                                    .lineLimit(1).minimumScaleFactor(0.5)
                            } else if mode288 == 2 && !shift288.isEmpty {
                                Text(store.shiftFirstChar(shift288))
                                    .font(.system(size: 9, weight: .bold))
                            }
                        }
                    }
                    .frame(height: 34)
                    .opacity(inMonth288 ? 1 : 0.35)
                }
            }
            Text(store.data.settings.shiftEnabled
                 ? "揀邊種模式上面即刻變邊種，唔使跳出主頁。"
                 : "排班顯示已關閉，預覽冇班次；開返即時見到。")
                .font(.caption2).foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func modeLabel(_ mode: Int, _ base: String) -> String {
        if store.data.settings.testModeFree { return base + "［測試模式免費］" }
        return "🔒 " + base
    }

    private func displayNameBinding(_ name: String) -> Binding<String> {
        Binding(
            get: { store.data.settings.shiftDisplayNames[name] ?? name },
            set: { v in
                let trimmed = String(v.trimmingCharacters(in: .whitespaces).prefix(2))
                if trimmed.isEmpty || trimmed == name {
                    store.data.settings.shiftDisplayNames[name] = nil
                } else {
                    store.data.settings.shiftDisplayNames[name] = trimmed
                }
            })
    }

    // MARK: - v1-274 班次鬧鐘 + 背景相
    private var shiftAlarmSection: some View {
        Section("⏰ 班次鬧鐘") {
            ForEach(store.allShiftNames, id: \.self) { name in
                HStack {
                    Text(store.shiftLabel(name) + "班")
                    Spacer()
                    if let spec = store.data.settings.shiftAlarms[name], !spec.isEmpty {
                        Text(spec.replacingOccurrences(of: "|", with: " 提早") + (spec.contains("|0") ? "" : "分"))
                            .foregroundColor(.secondary)
                        Button("清除") {
                            store.data.settings.shiftAlarms[name] = nil
                            store.scheduleShiftAlarms()
                        }.font(.caption)
                    } else {
                        Text("無").foregroundColor(.secondary)
                    }
                }
                HStack {
                    ForEach([0, 15, 30, 60], id: \.self) { early in
                        Button(early == 0 ? "準時" : "提早\(early)分") {
                            let cur = store.data.settings.shiftAlarms[name] ?? "07:00|0"
                            let hm = cur.split(separator: "|").first.map(String.init) ?? "07:00"
                            store.data.settings.shiftAlarms[name] = "\(hm)|\(early)"
                            store.scheduleShiftAlarms()
                        }.font(.caption)
                    }
                    DatePicker("", selection: Binding(
                        get: {
                            let spec = store.data.settings.shiftAlarms[name] ?? "07:00|0"
                            let hm = spec.split(separator: "|").first?.split(separator: ":") ?? []
                            var c = DateComponents(); c.hour = hm.count > 0 ? Int(hm[0]) ?? 7 : 7
                            c.minute = hm.count > 1 ? Int(hm[1]) ?? 0 : 0
                            return Calendar.hk.date(from: c) ?? Date()
                        },
                        set: { d in
                            let c = Calendar.hk.dateComponents([.hour, .minute], from: d)
                            let cur = store.data.settings.shiftAlarms[name] ?? "07:00|0"
                            let early = cur.split(separator: "|").dropFirst().first.map(String.init) ?? "0"
                            store.data.settings.shiftAlarms[name] =
                                String(format: "%02d:%02d|%@", c.hour ?? 7, c.minute ?? 0, early)
                            store.scheduleShiftAlarms()
                        }), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
            }
            Text(store.shiftAlarmStatus294)
                .font(.caption).foregroundColor(store.shiftAlarmDenied294 ? .red : .secondary)
                .onAppear { store.refreshShiftAlarmStatus294() }
            HStack {
                Button("🔔 測試鬧鐘（1分鐘後）") { store.testShiftAlarm294() }
                    .font(.caption)
                Spacer()
                if store.shiftAlarmDenied294 {
                    Button("去 iPhone 設定開通知") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }.font(.caption)
                }
            }
            Text("跟更表排未來60日、最近50個。iOS係通知加聲，唔係全屏響鈴，靜音／專注模式可能會靜咗，重要日子請另設電話鬧鐘。")
                .font(.caption).foregroundColor(.secondary)
        }
    }
    /// 背景狀態字（跟 Android：預設/上載圖片/純色/跟系統配色/跟隨主頁背景）
    func bgStatusLabel288(_ page: BgPage) -> String {
        if page != .home
            && (store.data.settings.bgShareAll
                || store.ownBackgroundConfig(for: page).followHome) {
            return "跟隨主頁背景"
        }
        switch store.ownBackgroundConfig(for: page).mode {
        case 1: return "上載圖片"
        case 2: return "純色"
        case 3: return "跟系統配色"
        default: return "預設"
        }
    }

    // MARK: - Theme / colour library / random pairing
    private var themeSection: some View {
        Section("🎨 主題") {
            HStack {
                Text("🎨 顏色庫").bold()
                Spacer()
                trioDots(currentTrio)
            }
            ColorPicker("主色", selection: hexBinding(\.themeHex))
            ColorPicker("柔色", selection: hexBinding(\.softHex))
            ColorPicker("底色", selection: hexBinding(\.backgroundHex))
            Text("預設配搭").font(.caption).foregroundColor(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 8) {
                ForEach(presetTrios.indices, id: \.self) { i in
                    Button { applyTrio(presetTrios[i]) } label: {
                        trioDots(presetTrios[i])
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Button("🎲 隨機配搭") { applyTrio(randomTrio()) }
                Spacer()
                Button("💾 儲存三色組") { saveCurrentTrio() }
            }
            Text("隨機配搭三隻色各自獨立抽，即時套用預覽；啱心水撳「儲存三色組」。")
                .font(.caption).foregroundColor(.secondary)
            if !store.data.settings.savedColorTrios.isEmpty {
                Text("已儲存三色組").font(.caption).foregroundColor(.secondary)
                ForEach(store.data.settings.savedColorTrios.indices, id: \.self) { i in
                    HStack {
                        Button { applyTrio(store.data.settings.savedColorTrios[i]) } label: {
                            trioDots(store.data.settings.savedColorTrios[i])
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        Button {
                            store.data.settings.savedColorTrios.remove(at: i)
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var currentTrio: [String] {
        [store.data.settings.themeHex, store.data.settings.softHex,
         store.data.settings.backgroundHex]
    }
    private func applyTrio(_ trio: [String]) {
        guard trio.count >= 3 else { return }
        store.data.settings.themeHex = trio[0]
        store.data.settings.softHex = trio[1]
        store.data.settings.backgroundHex = trio[2]
    }
    private func saveCurrentTrio() {
        let trio = currentTrio
        if !store.data.settings.savedColorTrios.contains(trio) {
            store.data.settings.savedColorTrios.append(trio)
        }
        message = "已儲存三色組"
    }
    /// Three independently drawn colours (main / soft / background).
    private func randomTrio() -> [String] {
        func draw(sat: ClosedRange<Double>, bri: ClosedRange<Double>) -> String {
            let c = UIColor(hue: CGFloat(Double.random(in: 0...1)),
                            saturation: CGFloat(Double.random(in: sat)),
                            brightness: CGFloat(Double.random(in: bri)),
                            alpha: 1)
            return Color(c).hexString
        }
        return [draw(sat: 0.55...0.9, bri: 0.55...0.9),
                draw(sat: 0.08...0.3, bri: 0.88...1.0),
                draw(sat: 0.0...0.12, bri: 0.94...1.0)]
    }
    private func trioDots(_ trio: [String]) -> some View {
        HStack(spacing: 4) {
            ForEach(trio.prefix(3).indices, id: \.self) { i in
                Circle().fill(Color(hex: trio[i]))
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Color.secondary.opacity(0.4), lineWidth: 1))
            }
        }
    }

    // MARK: - Page settings
    private var pageSection: some View {
        Section("🎨 頁面設定") {
            // v1-288 假期節日已扔返設定主頁獨立掣,呢度唔重覆
            VStack(alignment: .leading) {
                HStack {
                    Text("📐 畫面 UI 大小")
                    Spacer()
                    Text("\(Int((store.data.settings.uiScale * 100).rounded()))%").foregroundColor(.secondary)
                }
                Slider(value: percentBinding(\.uiScale), in: 80...200, step: 5)
            }
            VStack(alignment: .leading) {
                HStack {
                    Text("主頁半透明")
                    Spacer()
                    Text("\(Int((store.data.settings.homeAlpha * 100).rounded()))%").foregroundColor(.secondary)
                }
                Slider(value: percentBinding(\.homeAlpha), in: 20...100, step: 1)
            }
            Picker("每週開始日", selection: $store.data.settings.weekStart) {
                ForEach(1...7, id: \.self) { d in
                    Text(["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"][d - 1]).tag(d)
                }
            }
            HStack {
                Text("🖼️ 月曆圖片顯示")
                Spacer()
                Text("填滿").foregroundColor(.secondary)
            }
            Picker("預設主頁模式", selection: $store.data.settings.defaultHomeMode) {
                Text("今月").tag("month")
                Text("今週").tag("week")
                Text("今日").tag("today")
                Text("今年").tag("year")
            }
            Toggle("✏️ 自動偵測背景反轉字色", isOn: $store.data.settings.autoTextColor)
            Toggle("🌧️ 天氣特效", isOn: $store.data.settings.weatherEffects)
            Toggle("🔒 App 鎖（Face ID／密碼）", isOn: $store.data.settings.appLockEnabled)
            Text("開咗 App 鎖之後，離開 App 超過 10 秒返嚟要 Face ID 或密碼解鎖。")
                .font(.caption).foregroundColor(.secondary)
            Picker("🌐 多語言", selection: $store.data.settings.language) {
                Text("繁體中文（廣東話口語）").tag("yue")
                Text("繁體中文（書面語）").tag("hant")
                Text("简体中文").tag("hans")
                Text("English").tag("en")
            }
            .tutorialAnchor303("languageOptions")
        }
    }

    // MARK: - Support / ad removal / referral
    private var supportSection: some View {
        Section("❤️ 支持開發者") {
            HStack {
                supportButton("☕ HK$18")
                supportButton("🍜 HK$38")
                supportButton("🎁 HK$88")
            }
            if store.data.settings.adsRemoved {
                Text("🚫 廣告已刪除").foregroundColor(.secondary)
            } else if testAdRemoved {
                Text("🚫 廣告已刪除（測試模式）").foregroundColor(.secondary)
            } else {
                Button("🚫 刪除廣告 HK$78") { purchaseUnavailable() }
            }
            Text("付款經應用商店安全付款。iOS 版購買功能未接駁，暫時未開放，唔會扣錢。")
                .font(.caption).foregroundColor(.secondary)
            if store.referralAdsRemoved {
                Text("🎉 已集齊 10 位：免費免廣告").foregroundColor(.secondary)
            } else if store.referralHalfPriceEligible {
                Text("🎉 已集齊 5 位：刪廣告半價 HK$39 資格已解鎖！集齊 10 位免費。")
                    .font(.caption).foregroundColor(.secondary)
            }
            NavigationLink("🎁 推薦") { ReferralView() }
        }
    }

    private func supportButton(_ label: String) -> some View {
        Button(label) { purchaseUnavailable() }
            .frame(maxWidth: .infinity)
            .buttonStyle(.bordered)
    }
    private func purchaseUnavailable() {
        message = "經應用商店安全付款。iOS 版購買功能未接駁，暫時未開放，唔會扣錢。"
    }
    // MARK: - Fake test-mode ad box (settings entry only)
    private func maybeShowFakeAd() {
        guard store.data.settings.testModeFree,
              !store.data.settings.adsRemoved, !testAdRemoved else { return }
        let now = Date().timeIntervalSince1970
        guard now - fakeAdLastShown >= 90 else { return }   // 90s free re-entry
        fakeAdLastShown = now
        showFakeAd = true
    }

    private var fakeAdSheet: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                // Faint close: dismisses without granting test ad removal.
                Button {
                    showFakeAd = false
                } label: {
                    Image(systemName: "xmark").foregroundColor(.secondary.opacity(0.35))
                }
            }
            Text("廣告").font(.caption).foregroundColor(.secondary)
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(hex: store.data.settings.softHex))
                .frame(height: 180)
                .overlay(
                    VStack(spacing: 8) {
                        Text("🧪").font(.system(size: 44))
                        Text("測試模式廣告").bold()
                        Text("呢個係假廣告框，唔係真廣告，唔會賺錢。")
                            .font(.caption).foregroundColor(.secondary)
                    })
            Button {
                // First-popup grant: test-mode ad removal only. This is a
                // separate flag and never writes the paid adsRemoved flag.
                testAdRemoved = true
                showFakeAd = false
                message = "已領取測試模式去廣告"
            } label: {
                Text("領取測試模式去廣告").bold()
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .background(Color.red).foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            Spacer()
        }
        .padding()
        .presentationDetents([.medium])
    }

    // MARK: - Binding helpers
    private func hexBinding(_ keyPath: WritableKeyPath<AppSettings, String>) -> Binding<Color> {
        Binding(get: { Color(hex: store.data.settings[keyPath: keyPath]) },
                set: { store.data.settings[keyPath: keyPath] = $0.hexString })
    }
    /// Models stores uiScale/homeAlpha/shiftAlpha as Double fractions
    /// (1 = 100%, shiftAlpha default 0.49); sliders work in percent.
    private func percentBinding(_ keyPath: WritableKeyPath<AppSettings, Double>) -> Binding<Double> {
        Binding(get: { store.data.settings[keyPath: keyPath] * 100 },
                set: { store.data.settings[keyPath: keyPath] = $0 / 100 })
    }

    private func makeExport() {
        guard let raw = store.exportData() else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dayday-backup.json")
        try? raw.write(to: url, options: .atomic)
        exportURL = url
    }
    private func sendFeedback() async {
        // v300 測試模式唔真傳意見去後台
        guard !Sim300.isActive else {
            message = "測試模式（模擬新用戶）期間唔傳送意見，結束測試先用得返"
            return
        }
        sending = true
        defer { sending = false }
        // Same sendm8 private form as Android (hides developer email)
        guard let url = URL(string: "https://sendm8.com/f/sz9kew3zrb") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: String] = [
            "subject": "DaYDaY iOS 意見",
            "category": feedbackCategory,
            "message": feedbackText,
            "contact": feedbackContact,
            "app_version": "iOS 1.303",
            "device": UIDevice.current.model,
        ]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        if let (raw, resp) = try? await URLSession.shared.data(for: req),
           let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
           let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
           (obj["ok"] as? Bool) == true {
            message = "已傳送，多謝你嘅意見！"
            feedbackText = ""
        } else {
            message = "傳送失敗，請稍後再試"
        }
    }
}


// MARK: - v1-292 匯入 iPhone 月曆 / .ics 匯出檔(備份/還原入面)
// 淨係加,唔覆蓋唔刪現有資料;匯入前預覽揀選,重覆預設唔揀,
// 匯入前自動留本機備份檔。
struct ImportCandidate292: Identifiable {
    let id = UUID()
    var title: String
    var start: Date
    var end: Date
    var hasTime: Bool
    var location: String = ""
    var details: String = ""
    var repeatRule: RepeatRule = .none
    var repeatEnd: Date? = nil
    var source: String = ""
    var duplicate: Bool = false
}

struct CalendarImportView292: View {
    @EnvironmentObject var store: Store
    @State private var candidates: [ImportCandidate292] = []
    @State private var selected: Set<UUID> = []
    @State private var status292 = "揀來源：讀 iPhone 月曆，或者揀其他 App 匯出嘅 .ics 檔。匯入前會俾你預覽揀選，唔會覆蓋現有資料。"
    @State private var pickingICS = false
    @State private var calendars292: [EKCalendar] = []
    @State private var chosenCalIDs: Set<String> = []
    @State private var fromDate = Date().adding(days: -30)
    @State private var toDate = Date().adding(days: 365)
    @State private var busy292 = false
    private let ekStore = EKEventStore()

    var body: some View {
        List {
            Section("來源") {
                Button("📅 讀 iPhone 月曆") { Task { await loadPhoneCalendars() } }
                    .buttonStyle(.borderless).disabled(busy292)
                Button("📄 揀 .ics 匯出檔") { pickingICS = true }
                    .buttonStyle(.borderless).disabled(busy292)
                Text(status292).font(.caption).foregroundColor(.secondary)
            }
            if !calendars292.isEmpty {
                Section("iPhone 日曆（揀邊啲）") {
                    ForEach(calendars292, id: \.calendarIdentifier) { cal in
                        Toggle(cal.title, isOn: Binding(
                            get: { chosenCalIDs.contains(cal.calendarIdentifier) },
                            set: { on in
                                if on { chosenCalIDs.insert(cal.calendarIdentifier) }
                                else { chosenCalIDs.remove(cal.calendarIdentifier) }
                            }))
                    }
                    DatePicker("由", selection: $fromDate, displayedComponents: .date)
                    DatePicker("至", selection: $toDate, displayedComponents: .date)
                    Button("載入預覽") { loadPhoneEvents() }
                        .buttonStyle(.borderless).disabled(busy292 || chosenCalIDs.isEmpty)
                }
            }
            if !candidates.isEmpty {
                Section("預覽（\(candidates.count) 項，已揀 \(selected.count) 項）") {
                    HStack(spacing: 24) {
                        Button("全揀（唔計重覆）") {
                            selected = Set(candidates.filter { !$0.duplicate }.map(\.id))
                        }.buttonStyle(.borderless)
                        Button("全部唔揀") { selected = [] }.buttonStyle(.borderless)
                    }
                    ForEach(candidates) { c in
                        Toggle(isOn: Binding(
                            get: { selected.contains(c.id) },
                            set: { on in
                                if on { selected.insert(c.id) } else { selected.remove(c.id) }
                            })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.title.isEmpty ? "（冇標題）" : c.title)
                                    .foregroundColor(c.duplicate ? .secondary : .primary)
                                Text("\(dateText292(c))\(c.repeatRule == .none ? "" : " · \(c.repeatRule.label)")\(c.source.isEmpty ? "" : " · \(c.source)")\(c.duplicate ? " · 已有，重覆" : "")")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                        }
                    }
                    Button("匯入已揀 \(selected.count) 項") { doImport() }
                        .buttonStyle(.borderless).disabled(selected.isEmpty || busy292)
                }
            }
        }
        .navigationTitle("📥 匯入月曆")
        .fileImporter(isPresented: $pickingICS,
                      allowedContentTypes: [UTType(filenameExtension: "ics") ?? .data, .data]) { result in
            switch result {
            case .success(let url):
                let okAccess = url.startAccessingSecurityScopedResource()
                defer { if okAccess { url.stopAccessingSecurityScopedResource() } }
                if let raw = try? Data(contentsOf: url),
                   let text = String(data: raw, encoding: .utf8) ?? String(data: raw, encoding: .isoLatin1) {
                    setCandidates(parseICS292(text), sourceLabel: url.lastPathComponent)
                } else { status292 = "讀唔到個檔，確認係 .ics 匯出檔。" }
            case .failure:
                status292 = "揀檔取消／失敗。"
            }
        }
    }

    private func dateText292(_ c: ImportCandidate292) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hant_HK")
        f.timeZone = TimeZone(identifier: "Asia/Hong_Kong")
        f.dateFormat = c.hasTime ? "yyyy-MM-dd HH:mm" : "yyyy-MM-dd"
        if c.end.dayStart > c.start.dayStart {
            return "\(f.string(from: c.start)) 至 \(f.string(from: c.end))"
        }
        return f.string(from: c.start)
    }

    private func setCandidates(_ list: [ImportCandidate292], sourceLabel: String) {
        var out = list
        for i in out.indices { out[i].duplicate = isDuplicate292(out[i]) }
        out.sort { $0.start < $1.start }
        candidates = out
        selected = Set(out.filter { !$0.duplicate }.map(\.id))
        let dup = out.filter(\.duplicate).count
        status292 = out.isEmpty
            ? "\(sourceLabel)：搵唔到事項。"
            : "\(sourceLabel)：共 \(out.count) 項，\(dup) 項同現有重覆（預設唔揀）。核對完撳最底匯入。"
    }

    private func isDuplicate292(_ c: ImportCandidate292) -> Bool {
        store.data.events.contains { e in
            e.title == c.title && e.start.dayStart == c.start.dayStart
                && e.hasTime == c.hasTime
                && (!c.hasTime || Calendar.hk.component(.hour, from: e.time) == Calendar.hk.component(.hour, from: c.start)
                    && Calendar.hk.component(.minute, from: e.time) == Calendar.hk.component(.minute, from: c.start))
        }
    }

    private func doImport() {
        // 匯入前留本機備份,入錯都救得返
        if let local = store.exportData() {
            let stamp = Int(Date().timeIntervalSince1970)
            let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("dayday-before-import-\(stamp).json")
            try? local.write(to: url, options: .atomic)
        }
        let picked = candidates.filter { selected.contains($0.id) }
        for c in picked {
            var e = CalEvent()
            e.title = c.title
            e.start = c.start.dayStart
            e.end = max(c.start.dayStart, c.end.dayStart)
            e.hasTime = c.hasTime
            e.time = c.start
            e.location = c.location
            e.details = c.details
            e.repeatRule = c.repeatRule
            e.repeatEnd = c.repeatEnd
            store.data.events.append(e)
        }
        status292 = "已匯入 \(picked.count) 項入 DaYDaY，現有資料冇郁。匯入前備份已留喺本機。"
        candidates = []
        selected = []
    }

    // MARK: iPhone 月曆(EventKit,撳嗰陣先申請權限)
    private func loadPhoneCalendars() async {
        busy292 = true
        defer { busy292 = false }
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = (try? await ekStore.requestFullAccessToEvents()) ?? false
        } else {
            granted = await withCheckedContinuation { cont in
                ekStore.requestAccess(to: .event) { ok, _ in cont.resume(returning: ok) }
            }
        }
        guard granted else {
            status292 = "未俾月曆權限。去 iPhone 設定 > 私隱與保安 > 日曆，俾 DaYDaY 讀取，再返嚟試。"
            return
        }
        calendars292 = ekStore.calendars(for: .event)
        chosenCalIDs = Set(calendars292.map(\.calendarIdentifier))
        status292 = "讀到 \(calendars292.count) 個日曆，揀好日子範圍撳「載入預覽」。"
    }

    private func loadPhoneEvents() {
        let cals = calendars292.filter { chosenCalIDs.contains($0.calendarIdentifier) }
        let pred = ekStore.predicateForEvents(withStart: fromDate.dayStart,
                                              end: toDate.dayStart.adding(days: 1),
                                              calendars: cals)
        let evs = ekStore.events(matching: pred)
        let list = evs.map { ev -> ImportCandidate292 in
            var c = ImportCandidate292(title: ev.title ?? "",
                                       start: ev.startDate,
                                       end: ev.isAllDay ? ev.endDate.adding(days: -1) : ev.endDate,
                                       hasTime: !ev.isAllDay)
            c.location = ev.location ?? ""
            c.details = ev.notes ?? ""
            c.source = ev.calendar.title
            if let rule = ev.recurrenceRules?.first {
                switch rule.frequency {
                case .daily: c.repeatRule = .daily
                case .weekly: c.repeatRule = .weekly
                case .monthly: c.repeatRule = .monthly
                case .yearly: c.repeatRule = .yearly
                @unknown default: c.repeatRule = .none
                }
                if rule.interval > 1 { c.repeatRule = .none } // DaYDaY模型冇間隔,唔扮有
                c.repeatEnd = rule.recurrenceEnd?.endDate
            }
            return c
        }
        setCandidates(list, sourceLabel: "iPhone 月曆")
    }

    // MARK: .ics 解析(VEVENT;RRULE淨支援FREQ+UNTIL/COUNT,INTERVAL>1當不重覆)
    private func parseICS292(_ text: String) -> [ImportCandidate292] {
        // unfold:續行以空格/tab開頭
        var lines: [String] = []
        for raw in text.components(separatedBy: .newlines) {
            if (raw.hasPrefix(" ") || raw.hasPrefix("\t")), !lines.isEmpty {
                lines[lines.count - 1] += String(raw.dropFirst())
            } else { lines.append(raw.trimmingCharacters(in: .whitespaces)) }
        }
        var out: [ImportCandidate292] = []
        var cur: [String: (params: String, value: String)] = [:]
        var inEvent = false
        for line in lines {
            if line == "BEGIN:VEVENT" { inEvent = true; cur = [:]; continue }
            if line == "END:VEVENT" {
                inEvent = false
                if let c = candidateFromICS292(cur) { out.append(c) }
                continue
            }
            guard inEvent, let colon = line.firstIndex(of: ":") else { continue }
            let head = String(line[..<colon])
            let value = String(line[line.index(after: colon)...])
            let parts = head.split(separator: ";", maxSplits: 1).map(String.init)
            cur[parts[0].uppercased()] = (parts.count > 1 ? parts[1] : "", value)
        }
        return out
    }

    private func candidateFromICS292(_ f: [String: (params: String, value: String)]) -> ImportCandidate292? {
        guard let ds = f["DTSTART"], let start = parseICSDate292(ds) else { return nil }
        let allDay = ds.params.contains("VALUE=DATE") || ds.value.count == 8
        var end = start.date
        if let de = f["DTEND"], let parsed = parseICSDate292(de) {
            end = allDay ? parsed.date.adding(days: -1) : parsed.date
        } else if let dur = f["DURATION"] {
            end = start.date.addingTimeInterval(parseICSDuration292(dur.value))
            if allDay { end = end.adding(days: -1) }
        }
        var c = ImportCandidate292(title: unescapeICS292(f["SUMMARY"]?.value ?? ""),
                                   start: start.date, end: max(start.date, end),
                                   hasTime: !allDay)
        c.location = unescapeICS292(f["LOCATION"]?.value ?? "")
        c.details = unescapeICS292(f["DESCRIPTION"]?.value ?? "")
        c.source = ".ics"
        if let rrule = f["RRULE"]?.value {
            var kv: [String: String] = [:]
            for part in rrule.split(separator: ";") {
                let p = part.split(separator: "=", maxSplits: 1).map(String.init)
                if p.count == 2 { kv[p[0].uppercased()] = p[1] }
            }
            let interval = Int(kv["INTERVAL"] ?? "1") ?? 1
            if interval <= 1 {
                switch kv["FREQ"] {
                case "DAILY": c.repeatRule = .daily
                case "WEEKLY": c.repeatRule = .weekly
                case "MONTHLY": c.repeatRule = .monthly
                case "YEARLY": c.repeatRule = .yearly
                default: break
                }
            }
            if let until = kv["UNTIL"],
               let parsed = parseICSDate292((params: "", value: until)) {
                c.repeatEnd = parsed.date
            } else if let count = Int(kv["COUNT"] ?? ""), count > 1, c.repeatRule != .none {
                let step: Calendar.Component = c.repeatRule == .daily ? .day
                    : c.repeatRule == .weekly ? .weekOfYear
                    : c.repeatRule == .monthly ? .month : .year
                c.repeatEnd = Calendar.hk.date(byAdding: step, value: count - 1, to: c.start)
            }
        }
        return c
    }

    private func parseICSDate292(_ field: (params: String, value: String)) -> (date: Date, allDay: Bool)? {
        let v = field.value.trimmingCharacters(in: .whitespaces)
        var tz = TimeZone(identifier: "Asia/Hong_Kong")!
        if v.hasSuffix("Z") { tz = TimeZone(secondsFromGMT: 0)! }
        for part in field.params.split(separator: ";") {
            if part.hasPrefix("TZID="),
               let zone = TimeZone(identifier: String(part.dropFirst(5))) { tz = zone }
        }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.timeZone = tz
        for pattern in ["yyyyMMdd'T'HHmmss'Z'", "yyyyMMdd'T'HHmmss", "yyyyMMdd'T'HHmm", "yyyyMMdd"] {
            fmt.dateFormat = pattern
            if let d = fmt.date(from: v) { return (d, pattern == "yyyyMMdd") }
        }
        return nil
    }

    private func parseICSDuration292(_ v: String) -> TimeInterval {
        // PnDTnHnMnS 簡化版
        var total: TimeInterval = 0
        var num = ""
        for ch in v {
            if ch.isNumber { num.append(ch); continue }
            let n = Double(num) ?? 0; num = ""
            switch ch {
            case "W": total += n * 7 * 86400
            case "D": total += n * 86400
            case "H": total += n * 3600
            case "M": total += n * 60
            case "S": total += n
            default: break
            }
        }
        return total
    }

    private func unescapeICS292(_ v: String) -> String {
        v.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\N", with: "\n")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }
}

// MARK: - Developer PIN (local, hashed; no hardcoded secret)
/// First use sets a local developer PIN; only its SHA-256 hash is kept
/// in UserDefaults. Two wrong entries exit the app (Android parity).
/// There is deliberately no built-in/default password and no recovery:
/// forgetting the PIN means the panel stays locked on this device.
struct DevPINView: View {
    @Environment(\.dismiss) var dismiss
    var onSuccess: () -> Void
    @State private var pin = ""
    @State private var confirmPin = ""
    @State private var error = ""
    @State private var wrongCount = 0
    @AppStorage("dayday.devPinHash") private var storedHash = ""

    private var isFirstUse: Bool { storedHash.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section(isFirstUse ? "首次使用：設定開發者 PIN" : "開發者專用") {
                    SecureField(isFirstUse ? "設定 PIN（最少 4 位）" : "輸入 PIN",
                                text: $pin)
                        .keyboardType(.numberPad)
                    if isFirstUse {
                        SecureField("再輸入一次確認", text: $confirmPin)
                            .keyboardType(.numberPad)
                        Text("PIN 只會以雜湊保存喺呢部機，冇預設密碼，亦冇得找回，唔好唔記得。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                    if !error.isEmpty {
                        Text(error).font(.caption).foregroundColor(.red)
                    }
                    Button(isFirstUse ? "設定並進入" : "進入") { submit() }
                        .disabled(pin.count < 4)
                }
            }
            .navigationTitle("🧰 開發者面板")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func hash(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }
    private func submit() {
        if isFirstUse {
            guard pin == confirmPin else { error = "兩次 PIN 唔一樣"; return }
            storedHash = hash(pin)
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { onSuccess() }
            return
        }
        if hash(pin) == storedHash {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { onSuccess() }
        } else {
            wrongCount += 1
            pin = ""
            if wrongCount >= 2 {
                exit(0)   // wrong twice: exit (Android parity)
            }
            error = "唔好撞，此為開發者專用 😂"
        }
    }
}

// MARK: - Developer panel + 百寶袋
struct DeveloperPanelView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var showBaibao = false
    @State private var showFluoro = false
    @State private var showTown291 = false // v1-291 城鎮入口搬百寶袋2號
    @State private var notice = ""
    // v300 模擬新用戶:開始雙重確認
    @State private var simConfirmStep300 = 0
    @State private var simError300: String? = nil

    var body: some View {
        NavigationStack {
            List {
                Section("開發者面板") {
                    Toggle("🧪 測試模式免費", isOn: $store.data.settings.testModeFree)
                    HStack {
                        Text("邀請達標人數")
                        Spacer()
                        Text("\(store.data.settings.referralQualified)")
                            .foregroundColor(.secondary)
                    }
                    Text("推薦進度由後台查（夠 10 位推導免廣告）；購買未接駁。")
                        .font(.caption).foregroundColor(.secondary)
                    // v300 模擬新用戶第一次入App,結束還原所有原有資料
                    if Sim300.isActive {
                        Text("🧪 而家喺測試模式（模擬新用戶），撳畫面頂「結束測試」還原資料。")
                            .font(.caption).foregroundColor(.orange)
                    } else {
                        Button("🧪 模擬新用戶第一次入 App") {
                            simConfirmStep300 = 1
                        }
                        .foregroundColor(.orange)
                        Text("入測試前會快照成份原有資料並驗證，測試期間雲端/推薦停用；結束測試還原返，測試期間改嘅嘢唔保留。")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                Section {
                    HStack {
                        Spacer()
                        Button { showBaibao = true } label: {
                            VStack(spacing: 2) {
                                Text("🛍️").font(.system(size: 44))
                                Text("百寶袋").font(.caption.bold())
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !notice.isEmpty {
                    Section { Text(notice).foregroundColor(.secondary) }
                }
            }
            .navigationTitle("🧰 開發者面板")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("關閉") { dismiss() }.bold().foregroundColor(.red)
                }
            }
            .overlay {
                SimConfirmDialog303(
                    step: $simConfirmStep300,
                    title1: "模擬新用戶第一次入 App？",
                    message1: "畫面資料會暫時清走好似新安裝咁，由揀語言開始。原有資料會先快照，結束測試先還原。",
                    title2: "真係開始測試模式？",
                    message2: "快照寫入同驗證成功先會清資料入測試；失敗唔入、原有資料唔郁。",
                    confirmTitle: "開始測試") {
                    // v301 Sim300.enter係@MainActor,明寫assumeIsolated
                    let enterError301 = MainActor.assumeIsolated {
                        Sim300.enter(store: store)
                    }
                    if let err = enterError301 {
                        simError300 = err
                    } else {
                        dismiss()
                    }
                }
            }
            .alert(simError300 ?? "", isPresented: Binding(
                get: { simError300 != nil },
                set: { if !$0 { simError300 = nil } })) {
                Button("知道") { simError300 = nil }
            }
            .sheet(isPresented: $showBaibao) { baibaoSheet }
            .sheet(isPresented: $showFluoro) { fluoroSheet }
            // v1-291 城鎮淨係百寶袋2號入到,普通用戶月曆/縮放都入唔到
            .fullScreenCover(isPresented: $showTown291) {
                TownView(onExit287: { showTown291 = false })
            }
        }
    }

    /// 百寶袋: 10 numbered slots; #1 螢光筆, #2 城鎮遊戲(v1-291), the rest 未設定.
    private var baibaoSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(1...10, id: \.self) { n in
                        Button(n == 1 ? "1 螢光筆" : (n == 2 ? "2 城鎮遊戲" : "\(n)")) {
                            if n == 1 {
                                showBaibao = false
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                    showFluoro = true
                                }
                            } else if n == 2 {
                                showBaibao = false
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                    showTown291 = true
                                }
                            } else {
                                notice = "未設定"
                                showBaibao = false
                            }
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("🛍️ 百寶袋")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("關閉") { showBaibao = false }.bold().foregroundColor(.red)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var fluoroSheet: some View {
        NavigationStack {
            Form {
                Toggle("成個 App 嘅字變螢光色",
                       isOn: $store.data.settings.fluorescentEnabled)
                ColorPicker("🎨 螢光色", selection: Binding(
                    get: { Color(hex: store.data.settings.fluorescentHex) },
                    set: { store.data.settings.fluorescentHex = $0.hexString }))
                Text("螢光筆開咗之後，App 主要文字會跟螢光色顯示。")
                    .font(.caption).foregroundColor(.secondary)
            }
            .navigationTitle("螢光筆")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("關閉") { showFluoro = false }.bold().foregroundColor(.red)
                }
            }
        }
        .presentationDetents([.medium])
    }
}


struct CustomShiftView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    var body: some View {
        List {
            Section("自訂班次（最多2字元，如 AL／病假）") {
                ForEach(store.data.settings.customShifts) { cs in
                    HStack {
                        Text(cs.name).bold()
                        Spacer()
                        ColorPicker("", selection: Binding(
                            get: { Color(hex: cs.colorHex) },
                            set: { v in
                                if let i = store.data.settings.customShifts.firstIndex(where: { $0.id == cs.id }) {
                                    store.data.settings.customShifts[i].colorHex = v.hexString
                                }
                            })).labelsHidden()
                    }
                }
                .onDelete { idx in
                    let removed = idx.map { store.data.settings.customShifts[$0].name }
                    store.data.settings.customShifts.remove(atOffsets: idx)
                    for (k, v) in store.data.settings.overrides where removed.contains(v) {
                        store.data.settings.overrides[k] = nil
                    }
                }
                HStack {
                    TextField("新班次名", text: $name)
                    Button("新增") {
                        let n = String(name.trimmingCharacters(in: .whitespaces).prefix(2))
                        guard !n.isEmpty, !store.allShiftNames.contains(n) else { return }
                        store.data.settings.customShifts.append(CustomShift(name: n))
                        name = ""
                    }
                }
            }
        }
        .navigationTitle("單獨排班")
    }
}


/// 🎉 假期節日 (v1-46): country buttons; HK keeps public/labour modes,
/// 勞 badge and lunar toggle; other countries show/hide. Data 2026-2027.
struct HolidaySettingsView: View {
    @EnvironmentObject var store: Store
    private let columns = [GridItem(.flexible()), GridItem(.flexible())]
    var body: some View {
        List {
            Section("國家／地區") {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(holidayCountries) { c in
                        let selected = store.data.settings.holidayCountry == c.code
                        Button {
                            store.data.settings.holidayCountry = c.code
                            if store.data.settings.holidayMode == 0 { store.data.settings.holidayMode = 1 }
                        } label: {
                            Text("\(c.flag) \(c.name(language: store.data.settings.language))")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(selected ? Color.accentColor.opacity(0.18) : Color(.secondarySystemBackground))
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 2))
                                .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("顯示") {
                if store.data.settings.holidayCountry == "HK" {
                    Picker("假期顯示", selection: $store.data.settings.holidayMode) {
                        Text("關閉").tag(0); Text("公眾假期").tag(1); Text("勞工假期").tag(2)
                    }
                } else {
                    Toggle("顯示假期", isOn: Binding(
                        get: { store.data.settings.holidayMode != 0 },
                        set: { store.data.settings.holidayMode = $0 ? 1 : 0 }))
                }
                Toggle("顯示農曆", isOn: $store.data.settings.showLunar)
            }
            Section {
                Text("假期資料涵蓋 2026–2027 年（跟 Android v1-46 同一份官方查證資料：台灣行政院、中國國務院、新加坡 MOM、美國 OPM、英國 GOV.UK、加拿大聯邦、澳洲 Fair Work；加拿大省分、澳洲各州補假或有不同）。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .navigationTitle("🎉 假期節日")
    }
}

// MARK: - v1-289 背景（跟 Android：每一頁自己背景，唔設定跟主頁）
struct BackgroundHubView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ZStack {
            PageBackgroundView(page: .settings)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("🖼️ 背景").font(.title2).bold()
                    Text("每一頁可以有自己嘅背景；唔設定就跟隨主頁背景。")
                        .foregroundColor(.secondary)
                    ForEach(BgPage.allCases, id: \.rawValue) { page in
                        NavigationLink {
                            PageBackgroundSettingsView(page: page)
                        } label: {
                            Text("\(page.label) · \(statusLabel(page))").bold()
                                // v298 字色跟自己底色:systemBackground深色模式係黑底,
                                // 寫死深色字會黑底深字睇唔到,用primary自動配
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 18).padding(.vertical, 16)
                                .background(Color(.systemBackground).opacity(0.92))
                                .overlay(Capsule().stroke(Color.gray.opacity(0.35)))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    HStack {
                        Spacer()
                        Button("返回設定") { dismiss() }
                            .bold().foregroundColor(.primary)
                        Button("完成") { dismiss() }
                            .bold().foregroundColor(.white)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(Color.red).clipShape(Capsule())
                    }
                }
                .padding(18)
                .background(Color(.systemBackground).opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .padding(12)
            }
        }
        .navigationTitle("🖼️ 背景")
        .navigationBarTitleDisplayMode(.inline)
    }
    private func statusLabel(_ page: BgPage) -> String {
        if page != .home
            && (store.data.settings.bgShareAll
                || store.ownBackgroundConfig(for: page).followHome) {
            return "跟隨主頁背景"
        }
        switch store.ownBackgroundConfig(for: page).mode {
        case 1: return "上載圖片"
        case 2: return "純色"
        case 3: return "跟系統配色"
        default: return "預設"
        }
    }
}

struct PageBackgroundSettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var page: BgPage
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var showPicker = false
    @State private var showUnlockInfo = false
    @State private var showLockedInfo = false
    @State private var notice: String? = nil
    @State private var deleteCandidate: String? = nil

    private let solids: [(String, String)] = [
        ("淺藍灰", "#F3F5FB"), ("純白", "#FFFFFF"), ("粉紅", "#FDECEF"),
        ("淺綠", "#E6F4EA"), ("淺黃", "#FFF6DB"), ("淺紫", "#EFE7FB"),
        ("淺橙", "#FFF0E0"), ("深藍灰", "#232B3D"), ("深綠", "#17352B"),
        ("深紫", "#2B2140"),
    ]
    private var cfg: PageBackground { store.ownBackgroundConfig(for: page) }
    private var shareAll: Bool { store.data.settings.bgShareAll }

    var body: some View {
        ZStack {
            PageBackgroundView(page: page)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(page.label).font(.title2).bold()
                    Text(page == .home
                         ? "主頁背景即刻生效，月曆格保持實色，文字照樣睇得清。"
                         : "呢頁背景即刻生效，文字照樣睇得清。")
                        .foregroundColor(.secondary)
                    topToggle
                    if page == .home {
                        Toggle("每次開啟隨機主題背景",
                               isOn: $store.data.settings.bgRandomTheme)
                            .font(.headline)
                    }
                    entryButton("🌗 跟系統配色", selected: cfg.mode == 3) {
                        store.updateBackground(for: page) { $0.mode = 3 }
                        notice = "背景：跟系統配色"
                    }
                    entryButton("↩️ 預設背景", selected: cfg.mode == 0) {
                        store.updateBackground(for: page) { $0.mode = 0 }
                        notice = "背景：預設"
                    }
                    Text("🎨 預設純色背景").bold().padding(.top, 4)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5),
                              spacing: 6) {
                        ForEach(solids, id: \.1) { solid in
                            let sel = cfg.mode == 2
                                && cfg.colorHex.uppercased() == solid.1
                            Button {
                                store.updateBackground(for: page) {
                                    $0.mode = 2; $0.colorHex = solid.1
                                }
                                notice = "背景：純色 \(solid.0)"
                            } label: {
                                Text(sel ? "✓" : "")
                                    .foregroundColor(Color(hex: solid.1).luminance > 0.6 ? .black : .white)
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .background(Color(hex: solid.1))
                                    .overlay(RoundedRectangle(cornerRadius: 16)
                                        .stroke(sel ? Color.blue : Color.gray.opacity(0.4),
                                                lineWidth: sel ? 3 : 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    customColorRow
                    uploadSection
                    if let notice {
                        Text(notice).font(.caption).foregroundColor(.secondary)
                    }
                    HStack {
                        Spacer()
                        Button("返回背景") { dismiss() }
                            .bold().foregroundColor(.primary)
                        Button("完成") { dismiss() }
                            .bold().foregroundColor(.white)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(Color.red).clipShape(Capsule())
                    }
                }
                .padding(18)
                .background(Color(.systemBackground).opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .padding(12)
            }
        }
        .navigationTitle(page.label)
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $showPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            Task { await handlePicked(item) }
        }
        .alert("🔒 上載背景圖片", isPresented: $showUnlockInfo) {
            Button("取消", role: .cancel) {}
            Button("確定") { showPicker = true }
        } message: {
            Text("現階段［測試模式免費］。按確定解鎖10秒後回復上鎖狀態。")
        }
        .alert("🔒 上載背景圖片", isPresented: $showLockedInfo) {
            Button("知道") {}
        } message: {
            Text("暫時未開放")
        }
        .alert("刪走呢張上載相？", isPresented: Binding(
            get: { deleteCandidate != nil },
            set: { if !$0 { deleteCandidate = nil } })) {
            Button("取消", role: .cancel) { deleteCandidate = nil }
            Button("刪走", role: .destructive) {
                if let name = deleteCandidate { deleteUpload(name) }
                deleteCandidate = nil
            }
        } message: {
            Text("刪咗就冇得還原，確定刪走？")
        }
    }

    @ViewBuilder private var topToggle: some View {
        if page == .home {
            Toggle("共用全部背景", isOn: $store.data.settings.bgShareAll)
                .font(.headline)
            Text("剔咗之後設定頁、記數、日記、備忘背景全部跟主頁背景。")
                .font(.subheadline).foregroundColor(.secondary)
        } else {
            Toggle("跟隨主頁背景", isOn: Binding(
                get: { shareAll || cfg.followHome },
                set: { store.setBgFollowHome(page, $0) }))
                .font(.headline)
                .disabled(shareAll)
            if shareAll {
                Text("「共用全部背景」開緊，呢頁跟主頁背景；去主頁背景閂咗共用先可以分開設定。")
                    .font(.subheadline).foregroundColor(.secondary)
            } else if cfg.followHome {
                Text("跟隨緊主頁背景；取消剔選先會用下面自己嘅設定。")
                    .font(.subheadline).foregroundColor(.secondary)
            }
        }
    }

    private func entryButton(_ label: String, selected: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label).bold().foregroundColor(.primary) // v298 同上:system底配primary字
                Spacer()
                if selected { Text("（使用中）").foregroundColor(.secondary) }
            }
            .padding(.horizontal, 18).padding(.vertical, 14)
            .background(Color(.systemBackground).opacity(0.95))
            .overlay(Capsule().stroke(Color.gray.opacity(0.3)))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var customColorRow: some View {
        let isPreset = solids.contains { $0.1 == cfg.colorHex.uppercased() }
        let customSel = cfg.mode == 2 && !isPreset
        return HStack {
            Circle().fill(Color(hex: cfg.colorHex))
                .frame(width: 26, height: 26)
                .overlay(Circle().stroke(Color.gray.opacity(0.4)))
            Text(customSel ? "自訂顏色 \(cfg.colorHex)  ✓ 使用中" : "自訂顏色")
                .bold(customSel)
            Spacer()
            ColorPicker("🎨 色盤自訂", selection: Binding(
                get: { Color(hex: cfg.colorHex) },
                set: { v in
                    store.updateBackground(for: page) {
                        $0.mode = 2; $0.colorHex = v.hexString
                    }
                    notice = "背景：自訂顏色 \(v.hexString)"
                }))
                .fixedSize()
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color(.systemBackground).opacity(0.95))
        .overlay(RoundedRectangle(cornerRadius: 18)
            .stroke(customSel ? Color.blue : Color.gray.opacity(0.3),
                    lineWidth: customSel ? 2 : 1))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    @ViewBuilder private var uploadSection: some View {
        Text("📷 上載自己圖片").bold().padding(.top, 4)
        Toggle("每次開App隨機用上載背景", isOn: Binding(
            get: { cfg.randomUpload },
            set: { v in store.updateBackground(for: page, keepFollow: true) { $0.randomUpload = v } }))
            .font(.headline)
        Text(page == .home
             ? "開咗之後，每次開App會喺下面上載相入面隨機揀一張做背景；同「每次開啟隨機主題背景」一齊開嗰陣，依個優先。"
             : "開咗之後，每次開App會喺下面上載相入面隨機揀一張做呢頁背景。")
            .font(.subheadline).foregroundColor(.secondary)
        if cfg.pool.isEmpty {
            Text("未有上載相，撳下面上載第一張。").foregroundColor(.secondary)
        } else {
            Text("上載相 \(cfg.pool.count) / 12（撳縮圖即刻用，✕ 刪相）")
                .font(.subheadline).foregroundColor(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3),
                      spacing: 6) {
                ForEach(cfg.pool, id: \.self) { name in
                    thumbCell(name)
                }
            }
            VStack(alignment: .leading) {
                HStack {
                    Text("背景相不透明度"); Spacer()
                    Text("\(Int((store.data.settings.backgroundImageAlpha * 100).rounded()))%")
                        .foregroundColor(.secondary)
                }
                Slider(value: $store.data.settings.backgroundImageAlpha,
                       in: 0.05...1, step: 0.05)
            }
        }
        Button {
            if cfg.pool.count >= 12 {
                notice = "上載相已滿（12），刪走一張先再上載"
            } else if store.data.settings.testModeFree {
                // 上鎖功能而家測試模式免費：先彈提示，之後照開相簿
                showUnlockInfo = true
            } else {
                showLockedInfo = true
            }
        } label: {
            Text(store.data.settings.testModeFree
                 ? "🔒 上載背景圖片" : "🔒 上載背景圖片").bold()
                // v298 淺底(#E8EEF7)配深字,唔用secondary(深色模式近白,淨見鎖頭)
                .foregroundColor(Color(hex: "#1F2937"))
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Color(hex: "#E8EEF7")).clipShape(Capsule())
        }
        if !cfg.pool.isEmpty && cfg.mode == 1 {
            Button("移除背景圖片") {
                store.updateBackground(for: page) { $0.mode = 0 }
                notice = "背景圖片已移除"
            }
            .bold().foregroundColor(.red)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(Color(hex: "#FDECEF")).clipShape(Capsule())
        }
    }

    private func thumbCell(_ name: String) -> some View {
        let sel = cfg.mode == 1 && cfg.imageName == name
        let url = FileManager.default.urls(for: .documentDirectory,
                                           in: .userDomainMask)[0]
            .appendingPathComponent(name)
        return ZStack(alignment: .topTrailing) {
            Button {
                store.updateBackground(for: page) {
                    $0.mode = 1; $0.imageName = name
                }
                notice = "背景已更新"
            } label: {
                Group {
                    if let img = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: img).resizable().scaledToFill()
                    } else {
                        Color.gray.opacity(0.3)
                    }
                }
                .frame(height: 92)
                .clipped()
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .stroke(sel ? Color.blue : Color.gray.opacity(0.4),
                            lineWidth: sel ? 3 : 1))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            if sel {
                Text("✓").bold().foregroundColor(.white)
                    .frame(width: 24, height: 24)
                    .background(Color.blue).clipShape(Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: .bottomLeading)
                    .padding(6)
            }
            Button { deleteCandidate = name } label: {
                Text("✕").bold().foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(Color.black.opacity(0.6)).clipShape(Circle())
            }
            .padding(4)
        }
    }

    private func handlePicked(_ item: PhotosPickerItem) async {
        pickerItem = nil
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            notice = "開唔到相簿揀圖"
            return
        }
        // 壓縮儲存唔爆 size：縮到最長邊 1600 JPEG
        let jpeg = downscaledJPEG(data, maxSide: 1600)
        let name = "bg-\(page.rawValue)-\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        let url = FileManager.default.urls(for: .documentDirectory,
                                           in: .userDomainMask)[0]
            .appendingPathComponent(name)
        do {
            try jpeg.write(to: url, options: .atomic)
        } catch {
            notice = "上載相儲存失敗"
            return
        }
        store.updateBackground(for: page) {
            if !$0.pool.contains(name) { $0.pool.append(name) }
            $0.mode = 1
            $0.imageName = name
        }
        if store.data.settings.backgroundImageAlpha < 0.5 {
            store.data.settings.backgroundImageAlpha = 0.65
        }
        notice = "背景已更新"
    }

    private func deleteUpload(_ name: String) {
        store.updateBackground(for: page) {
            $0.pool.removeAll { $0 == name }
            if $0.imageName == name {
                if let first = $0.pool.first {
                    $0.imageName = first
                } else {
                    $0.imageName = ""
                    if $0.mode == 1 { $0.mode = 0 }
                }
            }
        }
        // 其他頁相池仲用緊就唔刪檔
        let stillUsed = BgPage.allCases.contains {
            store.ownBackgroundConfig(for: $0).pool.contains(name)
        }
        if !stillUsed {
            let url = FileManager.default.urls(for: .documentDirectory,
                                               in: .userDomainMask)[0]
                .appendingPathComponent(name)
            try? FileManager.default.removeItem(at: url)
        }
        notice = "上載相已刪走"
    }
}
