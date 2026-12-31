import SwiftUI
import UserNotifications

// v300 開發者面板「模擬新用戶第一次入 App」：
// 入測試前將成份原有資料快照去 Application Support/sim300-snapshot
// （UserDefaults 全部 key、Documents 全部檔、Application Support
// 全部檔），寫入後逐檔驗證大小＋defaults 可解析，先好清資料。
// Keychain token 唔清唔郁（雲端動作測試期間封鎖，唔會用到嚟覆蓋），
// Application Support 入面 token 後備檔有入快照、測試期間保留唔刪，
// 結束還原嗰陣以快照嗰份為準覆寫返。
// 結束測試還原快照，驗證成功先刪快照；失敗保留快照俾重試，
// 唔會重演 Android 測試全 0 繼承冇還原嗰次。

enum Sim300 {
    static let activeKey = "sim300.active"
    static var isActive: Bool {
        UserDefaults.standard.bool(forKey: activeKey)
    }
    static let enteredNotification = Notification.Name("sim300.entered")

    private static var fm: FileManager { .default }
    private static var documentsURL: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private static var appSupportURL: URL {
        fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }
    private static var snapshotURL: URL {
        appSupportURL.appendingPathComponent("sim300-snapshot", isDirectory: true)
    }
    private static func isTokenFile(_ name: String) -> Bool {
        name.hasPrefix("dayday-cloud-token-")
    }

    private struct Manifest: Codable {
        var files: [String: Int]   // "Documents/xxx" / "AppSupport/xxx" -> bytes
        var defaultsKeys: Int
    }

    // MARK: - 檔案工具
    private static func relativeFiles(under root: URL,
                                      excludingTop: Set<String> = []) -> [String] {
        guard let en = fm.enumerator(at: root,
                                     includingPropertiesForKeys: [.isRegularFileKey])
        else { return [] }
        var out: [String] = []
        for case let url as URL in en {
            let rel = url.path.replacingOccurrences(of: root.path + "/", with: "")
            if let top = rel.split(separator: "/").first,
               excludingTop.contains(String(top)) { continue }
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?
                .isRegularFile == true {
                out.append(rel)
            }
        }
        return out.sorted()
    }
    private static func fileSize(_ url: URL) -> Int? {
        guard let attrs = try? fm.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else { return nil }
        return size.intValue
    }
    private static func copyTree(from root: URL, to dest: URL,
                                 excludingTop: Set<String> = []) throws -> [String: Int] {
        var sizes: [String: Int] = [:]
        for rel in relativeFiles(under: root, excludingTop: excludingTop) {
            let src = root.appendingPathComponent(rel)
            let dst = dest.appendingPathComponent(rel)
            // v314 背景圖檔唔存在就犧牲嗰張,跳過唔好成份快照失敗;
            // 其他檔唔存在都跳過(列舉到但讀唔到),唔阻入測試模式。
            guard fm.fileExists(atPath: src.path) else { continue }
            do {
                try fm.createDirectory(at: dst.deletingLastPathComponent(),
                                       withIntermediateDirectories: true)
                if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
                try fm.copyItem(at: src, to: dst)
            } catch {
                if rel.lowercased().contains("background") { continue }
                throw error
            }
            sizes[rel] = fileSize(dst) ?? -1
        }
        return sizes
    }
    private static func clearTree(_ root: URL, keepTop: Set<String> = []) {
        let items = (try? fm.contentsOfDirectory(atPath: root.path)) ?? []
        for name in items where !keepTop.contains(name) {
            try? fm.removeItem(at: root.appendingPathComponent(name))
        }
    }
    private static func clearAppSupportKeepingSnapshotAndTokens() {
        let items = (try? fm.contentsOfDirectory(atPath: appSupportURL.path)) ?? []
        for name in items where name != "sim300-snapshot" && !isTokenFile(name) {
            try? fm.removeItem(at: appSupportURL.appendingPathComponent(name))
        }
    }

    // MARK: - 快照
    private static func makeSnapshot() throws {
        if fm.fileExists(atPath: snapshotURL.path) {
            try fm.removeItem(at: snapshotURL)
        }
        try fm.createDirectory(at: snapshotURL, withIntermediateDirectories: true)
        // UserDefaults 全部 key（唔包 sim300 自己嘅旗標）
        var dict = UserDefaults.standard.dictionaryRepresentation()
        dict = dict.filter { !$0.key.hasPrefix("sim300.") }
        let plist = try PropertyListSerialization.data(
            fromPropertyList: dict, format: .binary, options: 0)
        try plist.write(to: snapshotURL.appendingPathComponent("defaults.plist"),
                        options: .atomic)
        var files: [String: Int] = [:]
        for (rel, size) in try copyTree(
            from: documentsURL,
            to: snapshotURL.appendingPathComponent("Documents")) {
            files["Documents/" + rel] = size
        }
        for (rel, size) in try copyTree(
            from: appSupportURL,
            to: snapshotURL.appendingPathComponent("AppSupport"),
            excludingTop: ["sim300-snapshot"]) {
            files["AppSupport/" + rel] = size
        }
        let manifest = Manifest(files: files, defaultsKeys: dict.count)
        let raw = try JSONEncoder().encode(manifest)
        try raw.write(to: snapshotURL.appendingPathComponent("manifest.json"),
                      options: .atomic)
    }
    /// 逐檔對返 manifest 大小、defaults plist 解析得返，先算快照可用。
    private static func verifySnapshot() -> String? {
        let manifestURL = snapshotURL.appendingPathComponent("manifest.json")
        guard let raw = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: raw)
        else { return "快照清單讀唔到" }
        guard let plistRaw = try? Data(contentsOf:
                snapshotURL.appendingPathComponent("defaults.plist")),
              let obj = try? PropertyListSerialization.propertyList(
                from: plistRaw, options: [], format: nil),
              let dict = obj as? [String: Any],
              dict.count == manifest.defaultsKeys
        else { return "快照設定檔驗證失敗" }
        for (rel, size) in manifest.files {
            let url = snapshotURL.appendingPathComponent(rel)
            guard fileSize(url) == size else {
                return "快照檔案唔齊：\(rel)"
            }
        }
        return nil
    }

    // MARK: - 入 / 出測試模式（回傳 nil＝成功，唔係 nil＝錯誤訊息）
    @MainActor
    static func enter(store: Store) -> String? {
        guard !isActive else { return "已經喺測試模式" }
        store.flushSave300()
        do { try makeSnapshot() } catch {
            try? fm.removeItem(at: snapshotURL)
            return "快照失敗，冇入測試模式，原有資料冇郁：\(error.localizedDescription)"
        }
        if let err = verifySnapshot() {
            try? fm.removeItem(at: snapshotURL)
            return "快照驗證失敗（\(err)），冇入測試模式，原有資料冇郁"
        }
        // 快照驗證成功先清：畫面資料由零開始好似新安裝。
        // Keychain token 同 token 後備檔保留唔刪，雲端動作已封鎖。
        clearTree(documentsURL)
        clearAppSupportKeepingSnapshotAndTokens()
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys {
            defaults.removeObject(forKey: key)
        }
        defaults.set(true, forKey: activeKey)
        // 唔好俾 v299 舊用戶檢查喺測試中途將教學一次過當睇咗
        defaults.set(true, forKey: "tut299.existingUserChecked")
        defaults.synchronize()
        UNUserNotificationCenter.current()
            .removeAllPendingNotificationRequests()
        store.beginSimData300()
        NotificationCenter.default.post(name: enteredNotification, object: nil)
        return nil
    }

    @MainActor
    static func exit(store: Store) -> String? {
        guard isActive else { return "唔喺測試模式" }
        if let err = verifySnapshot() {
            return "還原唔到：\(err)。快照保留住，唔好刪 App，搵返快照再試。"
        }
        do {
            // 先清走測試期間嘅檔，再成份抄返快照
            clearTree(documentsURL)
            clearAppSupportKeepingSnapshotAndTokens()
            _ = try copyTree(
                from: snapshotURL.appendingPathComponent("Documents"),
                to: documentsURL)
            _ = try copyTree(
                from: snapshotURL.appendingPathComponent("AppSupport"),
                to: appSupportURL)
            // 還原 UserDefaults 全部 key
            let plistRaw = try Data(contentsOf:
                snapshotURL.appendingPathComponent("defaults.plist"))
            let obj = try PropertyListSerialization.propertyList(
                from: plistRaw, options: [], format: nil)
            guard let dict = obj as? [String: Any] else {
                return "還原設定失敗，快照保留住可以再試"
            }
            let defaults = UserDefaults.standard
            for key in defaults.dictionaryRepresentation().keys {
                defaults.removeObject(forKey: key)
            }
            for (key, value) in dict { defaults.set(value, forKey: key) }
            defaults.set(true, forKey: activeKey) // 還原驗證完先熄
            defaults.synchronize()
        } catch {
            return "還原失敗：\(error.localizedDescription)。快照保留住，可以再撳結束測試重試。"
        }
        if let err = verifySnapshot() {
            return "還原後快照驗證失敗（\(err)），快照保留住可以再試"
        }
        // 讀返還原咗嘅主資料檔入 Store，排返通知，先刪快照熄旗標
        store.reloadFromDisk300()
        try? fm.removeItem(at: snapshotURL)
        UserDefaults.standard.removeObject(forKey: activeKey)
        UserDefaults.standard.synchronize()
        store.rescheduleAll()
        return nil
    }
}

/// 手冊跳頁請求（跨 sheet 傳遞）：pending 係要喺主頁/搜尋出嘅教學，
/// returnToManual 係睇完返手冊揀單。
enum ManualTut300 {
    // v302 computed唔存static(同TutorialStore299,避static storage嫌疑)
    private static var defaults: UserDefaults { .standard }
    static var pending: TutorialKind299? {
        get {
            defaults.string(forKey: "tut300.manualPending")
                .flatMap { TutorialKind299(rawValue: $0) }
        }
        set {
            if let raw = newValue?.rawValue {
                defaults.set(raw, forKey: "tut300.manualPending")
            } else {
                defaults.removeObject(forKey: "tut300.manualPending")
            }
        }
    }
    static var returnToManual: Bool {
        get { defaults.bool(forKey: "tut300.returnManual") }
        set { defaults.set(newValue, forKey: "tut300.returnManual") }
    }
    /// 手冊跳去排班設定嗰陣，唔好同排班頁自己嘅首次教學卡疊住
    static var suppressShiftCard: Bool {
        get { defaults.bool(forKey: "tut300.suppressShift") }
        set { defaults.set(newValue, forKey: "tut300.suppressShift") }
    }
}


/// v303 雙重確認彈窗(自製,唔用system alert接力):
/// v300兩個alert接力,第一個閂嗰陣binding setter重置step=0
/// 冚走step2,撳繼續冇反應。同一個彈窗兩步內容,step唔經
/// 閂彈窗,唔會俾重置。入測試/結束測試共用。
struct SimConfirmDialog303: View {
    @Binding var step: Int          // 0唔出,1第一步,2第二步
    let title1: String
    let message1: String
    let title2: String
    let message2: String
    let confirmTitle: String
    let onConfirm: () -> Void
    var body: some View {
        if step > 0 {
            ZStack {
                Color.black.opacity(0.4).ignoresSafeArea()
                VStack(spacing: 14) {
                    Text(step == 1 ? title1 : title2)
                        .font(.headline).multilineTextAlignment(.center)
                    Text(step == 1 ? message1 : message2)
                        .font(.subheadline).foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) {
                        Button("取消") { step = 0 }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        if step == 1 {
                            Button("繼續") { step = 2 }
                                .bold().foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.blue)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            Button(confirmTitle) {
                                step = 0
                                onConfirm()
                            }
                            .bold().foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.red)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 340)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 6)
                .padding(.horizontal, 24)
            }
            .zIndex(60)
        }
    }
}

/// 測試模式長期橫額：頂部細膠囊，唔遮教學卡下一步掣。
/// 結束要雙重確認，錯誤明講、快照保留。
struct SimBanner300: View {
    @EnvironmentObject var store: Store
    @State private var confirmStep = 0
    @State private var errorText: String? = nil

    var body: some View {
        VStack {
            HStack(spacing: 10) {
                Text("🧪 測試模式（模擬新用戶）")
                    .font(.caption).bold().foregroundColor(.white)
                Button("結束測試") { confirmStep = 1 }
                    .font(.caption).bold()
                    .foregroundColor(.white)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Color.red)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Color.orange.opacity(0.95))
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
            Spacer()
        }
        .padding(.top, 4)
        .overlay {
            SimConfirmDialog303(
                step: $confirmStep,
                title1: "結束測試模式？",
                message1: "測試期間改嘅嘢全部唔保留，會還原返入測試之前嘅所有原有資料。",
                title2: "真係結束同還原？",
                message2: "還原成功先會刪快照；失敗會保留快照俾你再試。",
                confirmTitle: "結束測試，還原資料") {
                // v301 Sim300.exit係@MainActor,明寫assumeIsolated
                errorText = MainActor.assumeIsolated {
                    Sim300.exit(store: store)
                }
            }
        }
        .alert(errorText ?? "", isPresented: Binding(
            get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("知道") { errorText = nil }
        }
    }
}
