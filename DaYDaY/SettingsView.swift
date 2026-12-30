import SwiftUI
import UIKit
import UniformTypeIdentifiers
import CryptoKit
import PhotosUI

/// DaYDaY iOS settings, synced to Android v1-126 (secondary UI).
/// Honest limits: StoreKit purchases and the referral backend are NOT
/// wired on iOS yet. Cloud sync UI calls CloudSync (untested on device).
/// Test-mode ads are a fake box only.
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
    @State private var bgPickerItem: PhotosPickerItem? = nil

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
            // iOS冇嘅功能唔扮有:小工具(Android專用)冇放,
            // 新手教學手冊iOS未有冇放(交付報告講明)。
            ZStack {
                HomeBackground288()
                ScrollView {
                    VStack(spacing: 12) {
                        header288
                        HStack(spacing: 12) {
                            settingsButton288("☁️ 雲端同步", colors: ["#F9A8B8", "#F4728C"]) {
                                List { cloudSection287 }.homeList288()
                                    .navigationTitle("☁️ 雲端同步")
                            }
                            settingsButton288("💾 備份 / 還原", colors: ["#FBCFE8", "#F9A8D4"]) {
                                List { backupSection287 }.homeList288()
                                    .navigationTitle("💾 備份 / 還原")
                            }
                        }
                        settingsButton288("🎨 主題", colors: ["#FDE68A", "#F59E0B"]) {
                            List { themeSection }.homeList288()
                                .navigationTitle("🎨 主題")
                        }
                        settingsButton288(store.data.settings.backgroundImageName.isEmpty
                            ? "🖼️ 背景 · 上載圖片" : "🖼️ 背景 · 已上載圖片",
                            colors: ["#FEF9C3", "#FDE047"]) {
                            List { backgroundSection }.homeList288()
                                .navigationTitle("🖼️ 背景")
                        }
                        HStack(spacing: 12) {
                            settingsButton288("🗓️ 排班設定", colors: ["#DCFCE7", "#86EFAC"]) {
                                List { shiftSection; shiftAlarmSection }.homeList288()
                                    .navigationTitle("🗓️ 排班設定")
                            }
                            Button {
                                store.data.settings.shiftEnabled.toggle()
                            } label: {
                                Text(store.data.settings.shiftEnabled ? "關閉" : "開啟")
                                    .bold().foregroundColor(.red)
                                    .padding(.horizontal, 18).padding(.vertical, 14)
                                    .background(Color.white.opacity(0.85))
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
                        settingsButton288(languageLabel288, colors: ["#BFDBFE", "#60A5FA"]) {
                            List { languageSection288 }.homeList288()
                                .navigationTitle("🌐 多語言")
                        }
                        settingsButton288("🔒 App鎖 · \(store.data.settings.appLockEnabled ? "開" : "關")",
                            colors: ["#E9D5FF", "#C084FC"]) {
                            List { pageSection }.homeList288()
                                .navigationTitle("🎨 頁面設定")
                        }
                        settingsButton288("💬 意見收集", colors: ["#FBCFE8", "#F472B6"]) {
                            List { feedbackSection287 }.homeList288()
                                .navigationTitle("💬 意見收集")
                        }
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("關於").bold()
                                Text("現在使用版本 V1-288").foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("返回主頁") { dismiss288() }
                                .bold().foregroundColor(.blue)
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                }
            }
            .navigationTitle("🧰 \(store.t("settings"))")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                sequenceText = store.data.settings.sequence.joined(separator: ",")
                maybeShowFakeAd()
            }
            .sheet(isPresented: $showFakeAd) { fakeAdSheet }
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
                List { toolboxHeader; supportSection }.homeList288()
                    .navigationTitle("🧰 工具箱")
            } label: {
                Text("🎁\n推薦").font(.caption).bold().multilineTextAlignment(.center)
                    .foregroundColor(.orange)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.white.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain)
            NavigationLink {
                List { toolboxHeader; supportSection }.homeList288()
                    .navigationTitle("❤️ 支持開發者")
            } label: {
                Text("💰\n支持開發者").font(.caption).bold().multilineTextAlignment(.center)
                    .foregroundColor(.pink)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(Color.white.opacity(0.9))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }.buttonStyle(.plain)
            Spacer()
            if store.data.settings.testModeFree && !store.data.settings.adsRemoved {
                Text("🚫 測試模式免費刪廣告中").font(.caption).bold()
                    .foregroundColor(.white)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Color.blue)
                    .clipShape(Capsule())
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
        }
    }


    private var backupSection287: some View {
        Section("備份 / 還原") {
            Button("匯出備份 JSON") { makeExport() }
            if let url = exportURL {
                ShareLink(item: url) { Text("分享備份檔") }
            }
            Button("匯入備份 JSON") { importing = true }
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
            Text("現在使用版本 1.288（對齊 Android v1-288）").foregroundColor(.secondary)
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
            HStack(spacing: 14) {
                if connected {
                    Button("上載備份") { cloudAction { try await CloudSync.shared.uploadBackup(store.exportData() ?? Data(), to: provider); return "已上載去 \(provider.displayName)" } }
                    Button("下載還原") { cloudAction {
                        // v1-288 還原前守衛token+寫即時狀態,還原後驗證
                        CloudSync.shared.beginRestoreGuard287(provider)
                        // v1-286 還原前先留本機備份檔,還原錯都救得返;
                        // 唔叫用戶刪app/清資料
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
                        let still287 = CloudSync.shared.endRestoreGuard287(provider)
                        if ok287 {
                            return still287
                                ? "已由 \(provider.displayName) 還原，連接保留"
                                : "已還原，但連接冇咗，請重新連接（狀態見下面）"
                        }
                        return "下載咗但還原失敗：檔案唔啱，本機資料冇郁"
                    } }
                    // v1-285 登入過期唔使中斷再連:直接重新連接,狀態唔彈走
                    Button("重新連接") { cloudAction { try await CloudSync.shared.connect(provider); return "已重新連接 \(provider.displayName)" } }
                    Button("中斷", role: .destructive) { CloudSync.shared.disconnect(provider); cloudRefresh += 1 }
                } else {
                    Button("連接") { cloudAction { try await CloudSync.shared.connect(provider); return "已連接 \(provider.displayName)" } }
                }
            }.disabled(cloudBusy)
            // v1-288 即時狀態+錯誤碼,影相查邊步斷(唔含token)
            Text("狀態：\(CloudSync.shared.status287(provider))")
                .font(.caption2).foregroundColor(.secondary)
            if !CloudSync.shared.lastError286(provider).isEmpty {
                Text("最近錯誤：\(CloudSync.shared.lastError286(provider))")
                    .font(.caption2).foregroundColor(.red)
            }
        } // v1-277 刪.id(cloudRefresh):identity變會令List行重置彈返未登入位
    }
    private func cloudAction(_ work: @escaping () async throws -> String) {
        cloudBusy = true
        Task { @MainActor in
            do { message = try await work() }
            catch CloudSyncError.cancelled { message = "已取消連接，登入狀態保留。" }
            catch { message = error.localizedDescription }
            cloudBusy = false; cloudRefresh += 1
        }
    }

    // MARK: - Toolbox header (tap 5x = developer panel)
    private var toolboxHeader: some View {
        Section {
            HStack {
                Text("🧰 工具箱").font(.headline)
                Spacer()
                Text("DaYDaY v1.288").font(.caption).foregroundColor(.secondary)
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
                HStack {
                    TextField("循環序列（逗號分隔，如 A,P,N,O）", text: $sequenceText)
                    Button("套用") {
                        let parts = sequenceText.split(whereSeparator: { ",， ".contains($0) })
                            .map { String(String($0).trimmingCharacters(in: .whitespaces).prefix(2)) }
                            .filter { !$0.isEmpty }
                        if !parts.isEmpty { store.data.settings.sequence = parts }
                    }
                }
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
            Text("跟更表排未來60日。iOS係通知加聲，唔係全屏響鈴，靜音／專注模式可能會靜咗，重要日子請另設電話鬧鐘。")
                .font(.caption).foregroundColor(.secondary)
        }
    }
    private var backgroundSection: some View {
        Section("🖼️ 背景設定") {
            PhotosPicker(selection: $bgPickerItem, matching: .images) {
                Text(store.data.settings.backgroundImageName.isEmpty ? "揀背景相" : "換背景相")
            }
            .onChange(of: bgPickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        // v1-276 轉JPEG縮細(HEIC原檔寫做.jpg有機會讀唔到),
                        // 檔名加時間戳,換相即刻刷新唔俾舊圖cache住
                        let jpeg = downscaledJPEG(data, maxSide: 1600)
                        let name = "dayday-background-\(Int(Date().timeIntervalSince1970)).jpg"
                        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                            .appendingPathComponent(name)
                        try? jpeg.write(to: url, options: .atomic)
                        store.data.settings.backgroundImageName = name
                        if store.data.settings.backgroundImageAlpha < 0.5 {
                            store.data.settings.backgroundImageAlpha = 0.65
                        }
                        message = "背景相已套用"
                    }
                }
            }
            if !store.data.settings.backgroundImageName.isEmpty {
                VStack(alignment: .leading) {
                    HStack {
                        Text("背景相不透明度"); Spacer()
                        Text("\(Int((store.data.settings.backgroundImageAlpha * 100).rounded()))%")
                            .foregroundColor(.secondary)
                    }
                    Slider(value: $store.data.settings.backgroundImageAlpha, in: 0.05...1, step: 0.05)
                }
                Button("移除背景相", role: .destructive) {
                    store.data.settings.backgroundImageName = ""
                }
            }
            Text("背景相鋪滿主頁後面，拉軸調深淺即時見到。")
                .font(.caption).foregroundColor(.secondary)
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
            Divider()
            Text("🎁 邀請朋友").bold()
            if store.data.settings.referralCode.isEmpty {
                Button("生成我嘅邀請碼") {
                    store.data.settings.referralCode = Self.makeReferralCode()
                }
            } else {
                HStack {
                    Text(store.data.settings.referralCode)
                        .font(.system(.headline, design: .monospaced))
                    Spacer()
                    Button("複製") {
                        UIPasteboard.general.string = store.data.settings.referralCode
                        message = "已複製邀請碼"
                    }
                }
            }
            Text("已達標朋友：\(store.data.settings.referralQualified) 位")
                .font(.subheadline)
            Text("5 位達標：刪除廣告半價 HK$39；10 位達標：免費刪除廣告。")
                .font(.caption).foregroundColor(.secondary)
            Text("iOS 版邀請後端未接駁，達標人數暫時唔會更新；邀請碼可以先生成保存。")
                .font(.caption).foregroundColor(.secondary)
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
    private static func makeReferralCode() -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<8).map { _ in chars.randomElement() ?? "A" })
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
            "app_version": "iOS 1.288",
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
    @State private var notice = ""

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
                    Text("iOS 版邀請後端／購買未接駁，上面數字只係顯示，唔會自己更新。")
                        .font(.caption).foregroundColor(.secondary)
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
            .sheet(isPresented: $showBaibao) { baibaoSheet }
            .sheet(isPresented: $showFluoro) { fluoroSheet }
        }
    }

    /// 百寶袋: 10 numbered slots; #1 螢光筆, the rest 未設定.
    private var baibaoSheet: some View {
        NavigationStack {
            VStack(spacing: 12) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(1...10, id: \.self) { n in
                        Button(n == 1 ? "1 螢光筆" : "\(n)") {
                            if n == 1 {
                                showBaibao = false
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                    showFluoro = true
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
