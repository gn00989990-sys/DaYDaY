import Foundation
import SwiftUI
import UserNotifications

/// v1-289 背景頁面（跟 Android 主頁/設定頁/記數/日記 + iOS 備忘）
enum BgPage: String, CaseIterable {
    case home, settings, money, diary, memo
    var label: String {
        switch self {
        case .home: return "🖼️ 主頁背景"
        case .settings: return "⚙️ 設定頁背景"
        case .money: return "🧮 記數背景"
        case .diary: return "📔 日記背景"
        case .memo: return "📝 備忘背景"
        }
    }
}

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { save() }
    }
    /// v294 班次鬧鐘狀態（讀返 pending 先寫，唔扮已排好）
    @Published var shiftAlarmStatus294: String = "未查"
    @Published var shiftAlarmDenied294: Bool = false
    private var loading = true
    private var autoUploadTask295: Task<Void, Never>? = nil

    init() {
        if let loaded = Self.loadFromDisk() {
            data = loaded
        } else {
            data = AppData()
        }
        loading = false
        // v1-289 冷啟動：隨機背景抽選（上載隨機優先過隨機主題）
        applyRandomBackgroundOnOpen()
        // v1-289 推薦後台：註冊自己碼+每日上報+查進度（離線唔扮成功）
        // v300 測試模式唔真寫推薦後台
        if !Sim300.isActive {
            Task { await ReferralService.syncOnOpen(store: self) }
        }
    }

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("dayday-data.json")
    }
    private static func loadFromDisk() -> AppData? {
        guard let raw = try? Data(contentsOf: fileURL) else { return nil }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(AppData.self, from: raw)
    }
    private func save() {
        guard !loading else { return }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let raw = try? enc.encode(data) {
            try? raw.write(to: Self.fileURL, options: .atomic)
        }
        scheduleAutoUpload295()
    }
    // v295 雲端自動上傳：開關開+已連接+首次檢查過+本機唔係空，
    // 改完等 8 秒冇再改先上傳，唔會每打一隻字上傳一次。
    // 首次連接未檢查（雲端可能有舊備份、本機可能係空）絕不自動
    // 上傳覆蓋；要用戶手動上載/下載還原一次先解鎖自動。
    var isLocalEmpty295: Bool {
        data.events.isEmpty && data.diary.isEmpty && data.expenses.isEmpty
            && data.anniversaries.isEmpty && data.settings.sequence.isEmpty
    }
    func cloudFirstCheckDone295(_ p: CloudProvider) -> Bool {
        UserDefaults.standard.bool(forKey: "dayday.cloud.firstCheck295.\(p.rawValue)")
    }
    func markCloudFirstCheckDone295(_ p: CloudProvider) {
        UserDefaults.standard.set(true, forKey: "dayday.cloud.firstCheck295.\(p.rawValue)")
    }
    func cloudAutoUploadOn295(_ p: CloudProvider) -> Bool {
        p == .googleDrive ? data.settings.cloudAutoUploadGoogle295
                          : data.settings.cloudAutoUploadDropbox295
    }
    private func scheduleAutoUpload295() {
        // v300 測試模式雲端自動上傳停用,唔俾測試空資料冚雲端
        guard !loading, !Sim300.isActive else { return }
        let targets = CloudProvider.allCases.filter {
            cloudAutoUploadOn295($0) && CloudSync.shared.isConnected($0)
                && cloudFirstCheckDone295($0)
        }
        guard !targets.isEmpty, !isLocalEmpty295 else { return }
        autoUploadTask295?.cancel()
        autoUploadTask295 = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard let self, !Task.isCancelled, !self.isLocalEmpty295,
                  let payload = self.exportData() else { return }
            for p in targets where self.cloudAutoUploadOn295(p)
                && CloudSync.shared.isConnected(p)
                && self.cloudFirstCheckDone295(p) {
                // 失敗唔彈窗嘈用戶，狀態行有最近錯誤可查
                try? await CloudSync.shared.uploadBackup(payload, to: p)
            }
        }
    }
    /// v295 逐頁字色：跟該頁實際背景（純色/預設/跟系統/上載相洗淡）
    /// 白底黑字、深底白字；自動反色閂咗就跟系統字色。
    func pageInk295(for page: BgPage) -> Color {
        guard data.settings.autoTextColor else { return .primary }
        let cfg = backgroundConfig(for: page)
        switch cfg.mode {
        case 2: return Color(hex: cfg.colorHex).readableTextColor
        case 1: return .black   // 上載相上面有白色洗淡層
        case 3: return .primary // 跟系統配色，系統字色本身啱
        default: return Color(hex: data.settings.backgroundHex).readableTextColor
        }
    }
    // v300 模擬新用戶:入測試前 flush、入測試清成新安裝、結束讀返快照
    func flushSave300() { save() }
    func beginSimData300() { data = AppData() }
    func reloadFromDisk300() { data = Self.loadFromDisk() ?? AppData() }
    func exportData() -> Data? {
        var copy = data
        copy.exportedAtMs = Date().timeIntervalSince1970 * 1000 // v1-276 雙檔揀新
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(copy)
    }
    func importData(_ raw: Data) -> Bool {
        // v1-286 空檔/近空備份唔准覆蓋本機資料
        guard raw.count > 2 else { return false }
        // v1-276 Android檔(dayday-ios-backup.json,backup.json內容):
        // {app:"DaYDaY",prefs:{key:{t,v}}} 轉換入iOS月曆資料。
        // 以前iOS淨識讀自己格式,Android上載咩都拉唔到,係真兇。
        // v1-285 下載還原唔好冚走本機背景相:Android備份冇iOS背景檔,
        // 以前一還原 backgroundImageName 變空,背景即刻冇咗。
        let keepBgName = data.settings.backgroundImageName
        let keepBgAlpha = data.settings.backgroundImageAlpha
        let keepPageBgs = data.settings.pageBackgrounds
        let keepShareAll = data.settings.bgShareAll
        if let converted = Self.convertAndroidBackup276(raw) {
            let empty286 = converted.events.isEmpty && converted.diary.isEmpty
                && converted.expenses.isEmpty && converted.anniversaries.isEmpty
                && converted.settings.sequence.isEmpty
            guard !empty286 else { return false }
            data = converted
            data.settings.backgroundImageName = keepBgName
            data.settings.backgroundImageAlpha = keepBgAlpha
            if !keepPageBgs.isEmpty {
                data.settings.pageBackgrounds = keepPageBgs
                data.settings.bgShareAll = keepShareAll
            }
            rescheduleAll()
            return true
        }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard var decoded = try? dec.decode(AppData.self, from: raw) else { return false }
        let empty286 = decoded.events.isEmpty && decoded.diary.isEmpty
            && decoded.expenses.isEmpty && decoded.anniversaries.isEmpty
            && decoded.settings.sequence.isEmpty
        guard !empty286 else { return false }
        if decoded.settings.backgroundImageName.isEmpty {
            decoded.settings.backgroundImageName = keepBgName
            decoded.settings.backgroundImageAlpha = keepBgAlpha
        }
        // 舊備份冇逐頁背景（遷移得主頁一頁）唔好冚走本機逐頁設定
        if decoded.settings.pageBackgrounds.count <= 1 && keepPageBgs.count > 1 {
            decoded.settings.pageBackgrounds = keepPageBgs
            decoded.settings.bgShareAll = keepShareAll
        }
        data = decoded
        rescheduleAll()
        return true
    }

    /// Android prefs備份 -> iOS AppData。轉:排班循環/起點/覆寫/自訂班次/
    /// 班次色/事件/日記文字/記數/自訂種類/購物/固定開支/人工/紀念日/
    /// 班次鬧鐘/假期/農曆/週起點。圖片檔喺zip入面,呢份json冇,唔扮有。
    static func convertAndroidBackup276(_ raw: Data) -> AppData? {
        guard let root = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              root["app"] as? String == "DaYDaY",
              let prefs = root["prefs"] as? [String: Any] else { return nil }
        func val(_ k: String) -> Any? { (prefs[k] as? [String: Any])?["v"] }
        func str(_ k: String) -> String? { val(k) as? String }
        func int(_ k: String) -> Int? { (val(k) as? NSNumber)?.intValue }
        func bool(_ k: String) -> Bool? { val(k) as? Bool }
        func arr(_ k: String) -> [[String: Any]] {
            guard let s = str(k), let d = s.data(using: .utf8),
                  let a = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]]
            else { return [] }
            return a
        }
        func obj(_ k: String) -> [String: Any] {
            guard let s = str(k), let d = s.data(using: .utf8),
                  let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
            else { return [:] }
            return o
        }
        func hexColor(_ argb: Int) -> String {
            String(format: "#%02X%02X%02X", (argb >> 16) & 0xff,
                   (argb >> 8) & 0xff, argb & 0xff)
        }
        var out = AppData()
        out.exportedAtMs = (root["exportedAt"] as? NSNumber)?.doubleValue ?? 0
        var st = out.settings
        st.languageChosen = true
        if let cycle = str("cycle"), !cycle.isEmpty {
            st.sequence = cycle.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            st.shiftEnabled = !st.sequence.isEmpty
        }
        if let sd = str("start_date"), let d = Date.fromKey(sd) { st.shiftStart = d }
        st.overrides = obj("shift_overrides_v7").compactMapValues { $0 as? String }
        st.customShifts = arr("custom_shifts_v7").compactMap { o in
            guard let name = o["name"] as? String, !name.isEmpty else { return nil }
            var cs = CustomShift(); cs.name = name
            cs.colorHex = hexColor((o["color"] as? NSNumber)?.intValue ?? 0xFF0E9594)
            return cs
        }
        for (k, v) in obj("shift_colors_v10") {
            if let n = (v as? NSNumber)?.intValue { st.shiftColors[k] = hexColor(n) }
        }
        if let m = int("holiday_mode") { st.holidayMode = m }
        if let c = str("holiday_country_v1_46"), !c.isEmpty { st.holidayCountry = c }
        if let l = bool("lunar_v18") { st.showLunar = l }
        if let w = int("week_start") { // Android 1=一..7=日 -> iOS 1=日..7=六
            st.weekStart = (w % 7) + 1
        }
        if let fs = int("font_scale_pct"), fs > 0 {
            st.uiScale = min(max(Double(fs) / 100, 0.8), 2.0)
        }
        // 班次鬧鐘 shift_alarm258 {班:{on,hour,min,early}}
        for (k, v) in obj("shift_alarm258") {
            guard let o = v as? [String: Any],
                  (o["on"] as? Bool) == true else { continue }
            let h = (o["hour"] as? NSNumber)?.intValue ?? 7
            let m = (o["min"] as? NSNumber)?.intValue ?? 0
            let early = (o["early"] as? NSNumber)?.intValue ?? 0
            st.shiftAlarms[k] = String(format: "%02d:%02d|%d", h, m, early)
        }
        out.settings = st
        // 事件 events_v2
        out.events = arr("events_v2").compactMap { o in
            guard let ds = o["date"] as? String, let d = Date.fromKey(ds)
            else { return nil }
            var e = CalEvent()
            e.title = o["title"] as? String ?? ""
            let type = (o["type"] as? NSNumber)?.intValue
                ?? ((o["important"] as? Bool) == true ? 1 : 0)
            e.kind = (type & 1) != 0 ? .important : ((type & 2) != 0 ? .todo : .normal)
            e.done = (o["done"] as? Bool) ?? false
            e.start = d
            e.end = (o["endDate"] as? String).flatMap { Date.fromKey($0) } ?? d
            if let t = o["time"] as? String, !t.isEmpty {
                let hm = t.split(separator: ":").compactMap { Int($0) }
                if hm.count == 2 {
                    e.hasTime = true
                    e.time = Calendar.hk.date(bySettingHour: hm[0], minute: hm[1],
                                              second: 0, of: d) ?? d
                }
            }
            e.location = o["location"] as? String ?? ""
            e.details = o["details"] as? String ?? ""
            e.icon = o["icon"] as? String ?? ""
            switch (o["repeat"] as? NSNumber)?.intValue ?? 0 {
            case 1: e.repeatRule = .daily
            case 2: e.repeatRule = .weekly
            case 3: e.repeatRule = .monthly
            case 4: e.repeatRule = .yearly
            default: e.repeatRule = .none
            }
            e.repeatEnd = (o["repeatEnd"] as? String).flatMap { Date.fromKey($0) }
            let rem = (o["reminder"] as? NSNumber)?.intValue ?? -1
            e.reminderMinutes = rem >= 0 ? min(max(rem, 1), 10080) : nil
            return e
        }
        // 日記文字 diary_v9_yyyy-MM-dd
        for k in prefs.keys where k.hasPrefix("diary_v9_") {
            if let t = str(k), !t.isEmpty {
                out.diary[String(k.dropFirst("diary_v9_".count))] = t
            }
        }
        // 記數 expenses_v12
        out.expenses = arr("expenses_v12").compactMap { o in
            guard let ds = o["date"] as? String, let d = Date.fromKey(ds)
            else { return nil }
            var e = Expense(); e.date = d
            e.amountCents = (o["cents"] as? NSNumber)?.intValue ?? 0
            e.isIncome = (o["income"] as? Bool) ?? false
            e.category = o["cat"] as? String ?? "其他"
            e.catEmoji = o["catEmoji"] as? String ?? ""
            e.note = o["note"] as? String ?? ""
            return e.amountCents > 0 ? e : nil
        }
        out.customCategories = arr("custom_expense_cats_v1_49").compactMap { o in
            guard let name = o["name"] as? String, !name.isEmpty else { return nil }
            var c = CustomCategory(); c.name = name
            c.emoji = o["emoji"] as? String ?? "📌"
            c.scope = (o["scope"] as? NSNumber)?.intValue ?? 0
            return c
        }
        out.shopping = arr("shopping_v19").compactMap { o in
            guard let name = o["name"] as? String, !name.isEmpty else { return nil }
            var it = ShoppingItem(); it.name = name
            it.qty = max(1, (o["qty"] as? NSNumber)?.intValue ?? 1)
            it.priceCents = max(0, (o["price"] as? NSNumber)?.intValue ?? 0)
            it.bought = (o["bought"] as? Bool) ?? false
            it.recorded = (o["recorded"] as? Bool) ?? false
            return it
        }
        out.fixed = arr("fixed_expenses_v29").compactMap { o in
            guard let name = o["name"] as? String, !name.isEmpty else { return nil }
            var f = FixedItem(); f.name = name
            f.amountCents = max(0, (o["cents"] as? NSNumber)?.intValue ?? 0)
            return f
        }
        var pay = PaySettings()
        pay.monthlySalaryCents = int("monthly_salary_cents_v29") ?? 0
        for (k, v) in obj("pay_rates_v18") {
            guard let n = (v as? NSNumber)?.intValue else { continue }
            if k == "_ot" { pay.otRateCents = n } else { pay.shiftPayCents[k] = n }
        }
        pay.budgetCapCents = int("budget_cents_v18") ?? 0
        pay.customRows = arr("pay_custom_rows_v1_30").compactMap { o in
            guard let name = o["name"] as? String, !name.isEmpty else { return nil }
            var r = PayRow(); r.name = name
            let cents = (o["cents"] as? NSNumber)?.intValue ?? 0
            r.amountCents = abs(cents); r.isDeduction = cents < 0
            return r
        }
        out.pay = pay
        // 紀念日 anniversaries_v1_64 (repeat 3=每月 4=每年)
        out.anniversaries = arr("anniversaries_v1_64").compactMap { o in
            guard let ds = o["date"] as? String, let d = Date.fromKey(ds)
            else { return nil }
            var a = Anniversary()
            a.name = o["name"] as? String ?? ""
            a.date = d
            let icon = o["icon"] as? String ?? ""
            a.icon = icon.isEmpty || icon == "birthday" ? "🎂" : icon
            a.repeatMonthly = ((o["repeat"] as? NSNumber)?.intValue ?? 4) == 3
            a.showCountdown = (o["showCountdown"] as? Bool) ?? true
            let rem = (o["reminderMinutes"] as? NSNumber)?.intValue ?? -1
            a.reminderMinutes = rem >= 0 ? min(max(rem, 1), 10080) : nil
            return a
        }
        return out
    }

    // MARK: Shifts
    /// Shift for display/pay. Empty when 排班設定 is off (fresh installs, Android v1-118+).
    func shift(on date: Date) -> String {
        guard data.settings.shiftEnabled else { return "" }
        return rawShift(on: date)
    }
    func rawShift(on date: Date) -> String {
        if let o = data.settings.overrides[date.key] { return o }
        let seq = data.settings.sequence.filter { !$0.isEmpty }
        guard !seq.isEmpty else { return "" }
        let diff = daysBetween(data.settings.shiftStart, date)
        let idx = ((diff % seq.count) + seq.count) % seq.count
        return seq[idx]
    }
    func shiftColor(_ name: String) -> Color {
        if let hex = data.settings.shiftColors[name] { return Color(hex: hex) }
        if let cs = data.settings.customShifts.first(where: { $0.name == name }) { return Color(hex: cs.colorHex) }
        let palette = ["#F59E0B", "#3B82F6", "#8B5CF6", "#22C55E", "#EC4899", "#14B8A6", "#EF4444", "#6366F1"]
        let h = abs(name.hashValue) % palette.count
        return Color(hex: palette[h])
    }
    /// Renamed display name (shiftDisplayNames), falling back to the shift name
    func shiftLabel(_ name: String) -> String {
        let v = data.settings.shiftDisplayNames[name] ?? ""
        return v.isEmpty ? name : v
    }
    func shiftFirstChar(_ name: String) -> String { String(shiftLabel(name).prefix(1)) }
    /// Auto black/white text on a coloured background (if enabled)
    func textColor(on background: Color) -> Color {
        data.settings.autoTextColor ? background.readableTextColor : .white
    }
    var allShiftNames: [String] {
        // v1-285 循環序列有重複(A,A,P,P,N,N,N,O,O)係正常排法,
        // 但班次名單唔可以重複出現:去重保序,設定/圖例/鬧鐘共用。
        var names: [String] = []
        for n in data.settings.sequence where !names.contains(n) { names.append(n) }
        for cs in data.settings.customShifts where !names.contains(cs.name) { names.append(cs.name) }
        return names
    }

    // MARK: Holidays / lunar
    func holiday(on date: Date) -> (String, Bool)? {
        guard data.settings.holidayMode != 0 else { return nil }
        let country = data.settings.holidayCountry
        if country != "HK" {
            guard let h = worldHolidays[country]?[date.key] else { return nil }
            let name = data.settings.language == "hans" ? h.1 : (data.settings.language == "en" ? h.2 : h.0)
            return (name, false)   // 勞 badge is HK-only
        }
        guard let h = hkHolidays[date.key] else { return nil }
        if data.settings.holidayMode == 2 && !h.1 { return nil }
        return h
    }
    var holidayCountryInfo: HolidayCountry {
        holidayCountries.first { $0.code == data.settings.holidayCountry } ?? holidayCountries[0]
    }
    func lunarText(_ date: Date) -> String {
        var cal = Calendar(identifier: .chinese)
        cal.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
        let c = cal.dateComponents([.month, .day], from: date)
        let months = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "臘月"]
        let days = ["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
                    "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
                    "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"]
        guard let m = c.month, let d = c.day, (1...12).contains(m), (1...30).contains(d) else { return "" }
        return d == 1 ? months[m - 1] : days[d - 1]
    }

    // MARK: Events
    func events(on date: Date) -> [CalEvent] {
        data.events.filter { $0.occurs(on: date) }
            .sorted { a, b in
                let rank: (CalEvent) -> Int = { $0.kind == .important ? 0 : ($0.kind == .todo ? 1 : 2) }
                if rank(a) != rank(b) { return rank(a) < rank(b) }
                return a.title < b.title
            }
    }
    func upsertEvent(_ e: CalEvent) {
        if let i = data.events.firstIndex(where: { $0.id == e.id }) { data.events[i] = e }
        else { data.events.append(e) }
        scheduleReminder(e)
    }
    func deleteEvent(_ e: CalEvent) {
        data.events.removeAll { $0.id == e.id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [e.id.uuidString, e.id.uuidString + "-alarm"])
    }
    /// Reminder (reminderMinutes before start; legacy: at event time) + alarm.
    /// iOS cannot do Android's full-screen ringing alarm: both are local
    /// notifications with sound, and silent mode / Focus can still mute them.
    func scheduleReminder(_ e: CalEvent) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: [e.id.uuidString, e.id.uuidString + "-alarm"])
        var jobs: [(String, String, String, Date)] = []   // id, title, body, fire date
        if let mins = e.reminderMinutes {
            let base = eventStartDateTime(e)
            let fire = base.addingTimeInterval(-Double(min(max(mins, 1), 10080)) * 60)
            jobs.append((e.id.uuidString, e.title,
                         e.location.isEmpty ? "DaYDaY 事件提醒" : e.location, fire))
        } else if e.hasTime {
            jobs.append((e.id.uuidString, e.title,
                         e.location.isEmpty ? "DaYDaY 事件提醒" : e.location, eventStartDateTime(e)))
        }
        if let alarm = e.alarmDate {
            jobs.append((e.id.uuidString + "-alarm", "⏰ " + e.title,
                         "DaYDaY 鬧鐘提醒（iOS 通知，唔係全屏響鈴）", alarm))
        }
        let future = jobs.filter { $0.3 > Date() }
        guard !future.isEmpty else { return }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            for (id, title, body, fire) in future {
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default
                let comps = Calendar.hk.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            }
        }
    }
    func eventStartDateTime(_ e: CalEvent) -> Date {
        if e.hasTime {
            let t = Calendar.hk.dateComponents([.hour, .minute], from: e.time)
            return Calendar.hk.date(bySettingHour: t.hour ?? 9, minute: t.minute ?? 0,
                                    second: 0, of: e.start) ?? e.start
        }
        return Calendar.hk.date(bySettingHour: 9, minute: 0, second: 0, of: e.start) ?? e.start
    }
    func rescheduleAll() {
        for e in data.events { scheduleReminder(e) }
        for a in data.anniversaries { scheduleAnniversary(a) }
        scheduleShiftAlarms()
    }
    /// v294 班次鬧鐘：每班次時間+提早，跟更表排未來60日，
    /// 最近50個封頂（iOS pending 上限64，留位俾事件提醒）。
    /// 開鬧鐘先拎通知權限；拒絕就狀態寫未啟用，唔扮已排好。
    func scheduleShiftAlarms() {
        let center = UNUserNotificationCenter.current()
        let alarms = data.settings.shiftAlarms
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map(\.identifier).filter { $0.hasPrefix("shift-alarm-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            guard !alarms.isEmpty else {
                Task { @MainActor in
                    self.shiftAlarmStatus294 = "未啟用：未設定任何班次鬧鐘"
                    self.shiftAlarmDenied294 = false
                }
                return
            }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                guard granted else {
                    Task { @MainActor in
                        self.shiftAlarmStatus294 = "未啟用：通知權限未開，請去 iPhone 設定開啟 DaYDaY 通知"
                        self.shiftAlarmDenied294 = true
                    }
                    return
                }
                let cal = Calendar.hk
                var jobs: [(String, String, String, Date)] = []
                for offset in 0..<60 {
                    guard let day = cal.date(byAdding: .day, value: offset, to: Date().dayStart) else { continue }
                    let name = self.rawShift(on: day)
                    guard let spec = alarms[name], !spec.isEmpty else { continue }
                    let parts = spec.split(separator: "|")
                    let hm = parts[0].split(separator: ":")
                    guard hm.count == 2, let h = Int(hm[0]), let m = Int(hm[1]) else { continue }
                    let early = parts.count > 1 ? (Int(parts[1]) ?? 0) : 0
                    guard let fire0 = cal.date(bySettingHour: h, minute: m, second: 0, of: day) else { continue }
                    let fire = fire0.addingTimeInterval(-Double(early) * 60)
                    guard fire > Date() else { continue }
                    jobs.append(("shift-alarm-\(day.key)-\(name)",
                                 "⏰ DaYDaY \(self.shiftLabel(name))班",
                                 early > 0 ? "提早\(early)分鐘提醒" : "班次鬧鐘", fire))
                }
                jobs.sort { $0.3 < $1.3 }
                let capped = Array(jobs.prefix(50))
                let group = DispatchGroup()
                for (id, title, body, fire) in capped {
                    let content = UNMutableNotificationContent()
                    content.title = title
                    content.body = body
                    content.sound = .default
                    if #available(iOS 15.0, *) { content.interruptionLevel = .timeSensitive }
                    let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                    group.enter()
                    center.add(UNNotificationRequest(
                        identifier: id, content: content,
                        trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))) { _ in
                        group.leave()
                    }
                }
                group.notify(queue: .main) { self.refreshShiftAlarmStatus294() }
            }
        }
    }
    /// 讀返 pending 寫狀態：權限、已排數、下一個鬧鐘
    func refreshShiftAlarmStatus294() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            center.getPendingNotificationRequests { reqs in
                let mine = reqs.filter { $0.identifier.hasPrefix("shift-alarm-") }
                let next = mine.compactMap { req -> (Date, String)? in
                    guard let t = req.trigger as? UNCalendarNotificationTrigger,
                          let d = t.nextTriggerDate() else { return nil }
                    return (d, req.content.title)
                }.sorted { $0.0 < $1.0 }.first
                let df = DateFormatter()
                df.locale = Locale(identifier: "zh_Hant_HK")
                df.dateFormat = "M月d日 HH:mm"
                let text: String
                let denied: Bool
                switch settings.authorizationStatus {
                case .authorized, .provisional, .ephemeral:
                    denied = false
                    if let next {
                        text = "權限已開｜已排 \(mine.count) 個｜下一個 \(df.string(from: next.0)) \(next.1)"
                    } else {
                        text = "權限已開｜已排 0 個（未來60日冇啱班次）"
                    }
                case .denied:
                    denied = true
                    text = "未啟用：通知權限已拒絕，請去 iPhone 設定開啟 DaYDaY 通知"
                default:
                    denied = false
                    text = "未啟用：通知權限未申請，設定班次鬧鐘嗰陣會彈出申請"
                }
                Task { @MainActor in
                    self.shiftAlarmStatus294 = text
                    self.shiftAlarmDenied294 = denied
                }
            }
        }
    }
    /// 測試鬧鐘：1分鐘後響，驗權限+聲
    func testShiftAlarm294() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else {
                Task { @MainActor in
                    self.shiftAlarmStatus294 = "未啟用：通知權限未開，測試鬧鐘冇排"
                    self.shiftAlarmDenied294 = true
                }
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "⏰ DaYDaY 測試鬧鐘"
            content.body = "聽到聲即係通知權限同聲都正常"
            content.sound = .default
            if #available(iOS 15.0, *) { content.interruptionLevel = .timeSensitive }
            center.add(UNNotificationRequest(
                identifier: "shift-alarm-test294", content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 60, repeats: false))) { _ in
                Task { @MainActor in
                    self.shiftAlarmStatus294 = "測試鬧鐘已排：1分鐘後響，請鎖屏等"
                }
            }
        }
    }
    var backgroundImageURL: URL? { backgroundImageURL(for: .home) }

    // MARK: - v1-289 逐頁背景 API（俾 Calendar/Money/Diary/Memo 用）
    // 用法：ZStack { PageBackgroundView(page: .money); 內容 }
    // 或者自己攞：store.backgroundConfig(for: .money)（已解析共用/跟隨）、
    // store.backgroundImageURL(for: .money)、store.backgroundSolidHex(for: .money)
    /// 該頁自己嘅原始設定（未解析跟隨）
    func ownBackgroundConfig(for page: BgPage) -> PageBackground {
        if let cfg = data.settings.pageBackgrounds[page.rawValue] { return cfg }
        var cfg = PageBackground()
        if page == .home {
            cfg.followHome = false
            cfg.colorHex = data.settings.backgroundHex
            let n = data.settings.backgroundImageName
            if !n.isEmpty { cfg.mode = 1; cfg.imageName = n; cfg.pool = [n] }
        }
        return cfg
    }
    /// 該頁實際用嘅背景：共用全部開、或該頁跟隨主頁，就用主頁嗰份
    func backgroundConfig(for page: BgPage) -> PageBackground {
        if page != .home
            && (data.settings.bgShareAll || ownBackgroundConfig(for: page).followHome) {
            return ownBackgroundConfig(for: .home)
        }
        return ownBackgroundConfig(for: page)
    }
    func backgroundImageURL(for page: BgPage) -> URL? {
        let cfg = backgroundConfig(for: page)
        guard cfg.mode == 1, !cfg.imageName.isEmpty else { return nil }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(cfg.imageName)
    }
    /// 純色模式先有值；預設/上載/跟系統回 nil
    func backgroundSolidHex(for page: BgPage) -> String? {
        let cfg = backgroundConfig(for: page)
        return cfg.mode == 2 ? cfg.colorHex : nil
    }
    /// 改該頁背景；主頁同步返舊欄位（backgroundHex/backgroundImageName）
    /// 俾舊版/舊備份照讀到。非主頁改嘢自動取消跟隨主頁。
    func updateBackground(for page: BgPage, keepFollow: Bool = false,
                          _ mutate: (inout PageBackground) -> Void) {
        var cfg = ownBackgroundConfig(for: page)
        mutate(&cfg)
        if page != .home && !keepFollow { cfg.followHome = false }
        cfg.pool = Array(cfg.pool.prefix(12))
        data.settings.pageBackgrounds[page.rawValue] = cfg
        if page == .home {
            data.settings.backgroundImageName = cfg.mode == 1 ? cfg.imageName : data.settings.backgroundImageName
            if cfg.mode == 2 { data.settings.backgroundHex = cfg.colorHex }
        }
    }
    func setBgFollowHome(_ page: BgPage, _ follow: Bool) {
        var cfg = ownBackgroundConfig(for: page)
        cfg.followHome = follow
        data.settings.pageBackgrounds[page.rawValue] = cfg
    }
    /// 冷啟動隨機（跟 Android applyRandomOnOpen）：每頁隨機上載優先，
    /// 主頁抽到上載就唔再行隨機主題背景；隨機主題=預設純色+現用上載相。
    func applyRandomBackgroundOnOpen() {
        var homeUploadRandom = false
        for page in BgPage.allCases {
            let cfg = ownBackgroundConfig(for: page)
            guard cfg.randomUpload, !cfg.pool.isEmpty else { continue }
            var pick = cfg.pool.randomElement() ?? cfg.imageName
            if cfg.pool.count > 1 {
                while pick == cfg.imageName {
                    pick = cfg.pool.randomElement() ?? pick
                }
            }
            updateBackground(for: page, keepFollow: true) { $0.mode = 1; $0.imageName = pick }
            if page == .home { homeUploadRandom = true }
        }
        if !homeUploadRandom && data.settings.bgRandomTheme {
            let solids = ["#F3F5FB", "#FFFFFF", "#FDECEF", "#E6F4EA", "#FFF6DB",
                          "#EFE7FB", "#FFF0E0", "#232B3D", "#17352B", "#2B2140"]
            let home = ownBackgroundConfig(for: .home)
            let hasImg = !home.imageName.isEmpty
            let pick = Int.random(in: 0..<(solids.count + (hasImg ? 1 : 0)))
            if hasImg && pick == solids.count {
                updateBackground(for: .home) { $0.mode = 1 }
            } else {
                updateBackground(for: .home) { $0.mode = 2; $0.colorHex = solids[pick] }
            }
        }
    }

    // MARK: - v1-289 推薦推導（跟 Android referralAdsRemoved）
    var referralAdsRemoved: Bool { data.settings.referralQualified >= 10 }
    var referralHalfPriceEligible: Bool { data.settings.referralQualified >= 5 }
    /// 付費或推薦夠10位先算永久免廣告（測試模式唔計入）
    var adsRemovedEffective: Bool { data.settings.adsRemoved || referralAdsRemoved }

    // MARK: Anniversaries (v1-126 sync)
    func anniversaries(on date: Date) -> [Anniversary] {
        data.anniversaries.filter { $0.occurs(on: date) }
            .sorted { $0.name < $1.name }
    }
    var upcomingAnniversaries: [Anniversary] {
        data.anniversaries.sorted { $0.daysUntil() < $1.daysUntil() }
    }
    func upsertAnniversary(_ a: Anniversary) {
        if let i = data.anniversaries.firstIndex(where: { $0.id == a.id }) {
            data.anniversaries[i] = a
        } else { data.anniversaries.append(a) }
        scheduleAnniversary(a)
    }
    func deleteAnniversary(_ a: Anniversary) {
        data.anniversaries.removeAll { $0.id == a.id }
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: ["anniv-" + a.id.uuidString])
    }
    func scheduleAnniversary(_ a: Anniversary) {
        let center = UNUserNotificationCenter.current()
        let id = "anniv-" + a.id.uuidString
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let mins = a.reminderMinutes else { return }
        let clamped = min(max(mins, 1), 10080)
        var fire = (Calendar.hk.date(bySettingHour: 9, minute: 0, second: 0,
                                     of: a.nextDate()) ?? a.nextDate())
            .addingTimeInterval(-Double(clamped) * 60)
        if fire <= Date() {
            // this cycle already passed: aim at the following occurrence
            let after = a.nextDate().adding(days: 1)
            fire = (Calendar.hk.date(bySettingHour: 9, minute: 0, second: 0,
                                     of: a.nextDate(from: after)) ?? after)
                .addingTimeInterval(-Double(clamped) * 60)
        }
        guard fire > Date() else { return }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = a.iconDisplay295 + a.name
            content.body = "DaYDaY 紀念日提醒"
            content.sound = .default
            let comps = Calendar.hk.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    // MARK: Diary photos / search / month affairs (v1-126 sync)
    func hasDiary(on date: Date) -> Bool {
        if let t = data.diary[date.key], !t.isEmpty { return true }
        return !(data.diaryPhotos[date.key] ?? []).isEmpty
    }
    func diaryPhotos(on date: Date) -> [DiaryPhoto] { data.diaryPhotos[date.key] ?? [] }
    func setDiaryPhotos(_ photos: [DiaryPhoto], on date: Date) {
        data.diaryPhotos[date.key] = photos.isEmpty ? nil : photos
    }
    struct SearchResults {
        var events: [CalEvent] = []
        var diary: [(String, String)] = []        // dateKey, text
        var anniversaries: [Anniversary] = []
        var isEmpty: Bool { events.isEmpty && diary.isEmpty && anniversaries.isEmpty }
    }
    func search(_ query: String) -> SearchResults {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return SearchResults() }
        var r = SearchResults()
        r.events = data.events.filter {
            $0.title.lowercased().contains(q) || $0.location.lowercased().contains(q)
                || $0.details.lowercased().contains(q)
        }.sorted { $0.start < $1.start }
        r.diary = data.diary.filter { $0.value.lowercased().contains(q) }
            .sorted { $0.key > $1.key }.map { ($0.key, $0.value) }
        r.anniversaries = data.anniversaries.filter { $0.name.lowercased().contains(q) }
            .sorted { $0.daysUntil() < $1.daysUntil() }
        return r
    }
    /// 本月事務: events occurring in the month + anniversaries falling in it
    func monthAffairs(_ month: Date) -> (events: [CalEvent], anniversaries: [Anniversary]) {
        let cal = Calendar.hk
        guard let first = cal.date(from: cal.dateComponents([.year, .month], from: month)),
              let range = cal.range(of: .day, in: .month, for: month) else { return ([], []) }
        let days = range.map { first.adding(days: $0 - 1) }
        let evs = data.events.filter { e in days.contains { e.occurs(on: $0) } }
            .sorted { $0.start < $1.start }
        let anns = data.anniversaries.filter { a in days.contains { a.occurs(on: $0) } }
            .sorted { $0.nextDate(from: first) < $1.nextDate(from: first) }
        return (evs, anns)
    }
    /// Save a confirmed voice/text parse. Call ONLY after user confirmation.
    func saveParsed(_ p: ParsedVoiceInput, as kind: VoiceRouteKind) {
        switch kind {
        case .event:
            var e = CalEvent(start: p.date, end: p.date)
            e.title = p.title
            e.hasTime = p.hasTime
            e.time = p.time
            upsertEvent(e)
        case .expense:
            data.expenses.append(Expense(date: p.date, amountCents: p.amountCents,
                                         isIncome: p.isIncome, category: "📌其他",
                                         catEmoji: "📌", note: p.title))
        case .anniversary:
            var a = Anniversary()
            a.name = p.title
            a.date = p.date
            upsertAnniversary(a)
        case .ambiguous:
            break   // never save unrouted input
        }
    }

    // MARK: Money summaries
    func monthExpenses(_ month: Date) -> [Expense] {
        let c = Calendar.hk.dateComponents([.year, .month], from: month)
        return data.expenses.filter {
            let e = Calendar.hk.dateComponents([.year, .month], from: $0.date)
            return e.year == c.year && e.month == c.month
        }
    }
    func dayExpenseTotal(_ date: Date) -> Int {
        data.expenses.filter { $0.date.key == date.key && !$0.isIncome }.reduce(0) { $0 + $1.amountCents }
    }
    /// (pay, income, dailyExpense, fixed, net) for a month — mirrors Android interlinked overview
    func monthMoney(_ month: Date) -> (pay: Int, income: Int, expense: Int, fixed: Int, net: Int) {
        let exps = monthExpenses(month)
        let income = exps.filter { $0.isIncome }.reduce(0) { $0 + $1.amountCents }
        let expense = exps.filter { !$0.isIncome }.reduce(0) { $0 + $1.amountCents }
        let fixed = data.fixed.reduce(0) { $0 + $1.amountCents }
        // pay from roster
        var pay = data.pay.monthlySalaryCents
        let cal = Calendar.hk
        if let range = cal.range(of: .day, in: .month, for: month),
           let first = cal.date(from: cal.dateComponents([.year, .month], from: month)) {
            for d in range {
                let date = first.adding(days: d - 1)
                pay += data.pay.shiftPayCents[shift(on: date)] ?? 0
            }
        }
        pay += Int(Double(data.pay.otRateCents) * data.pay.otHours)
        for row in data.pay.customRows {
            pay += row.isDeduction ? -row.amountCents : row.amountCents
        }
        return (pay, income, expense, fixed, pay + income - expense - fixed)
    }

    // MARK: i18n (basic: tab / section labels)
    func t(_ key: String) -> String {
        let table: [String: [String: String]] = [
            "calendar": ["yue": "月曆", "hans": "月历", "en": "Calendar"],
            "memo": ["yue": "備忘錄", "hans": "备忘录", "en": "Memo"],
            "money": ["yue": "記數", "hans": "记数", "en": "Expenses"],
            "weather": ["yue": "天氣", "hans": "天气", "en": "Weather"],
            "settings": ["yue": "設定", "hans": "设置", "en": "Settings"],
            "diary": ["yue": "日記", "hans": "日记", "en": "Diary"],
            "events": ["yue": "事件", "hans": "事件", "en": "Events"],
            "today": ["yue": "今日", "hans": "今日", "en": "Today"],
            "anniversary": ["yue": "紀念日", "hans": "纪念日", "en": "Anniversaries"],
            "search": ["yue": "搜索", "hans": "搜索", "en": "Search"],
            "monthAffairs": ["yue": "本月事務", "hans": "本月事务", "en": "This Month"],
            "voice": ["yue": "語音加嘢", "hans": "语音添加", "en": "Voice Add"],
        ]
        let lang = data.settings.language == "hant" ? "yue" : data.settings.language
        return table[key]?[lang] ?? table[key]?["yue"] ?? key
    }
}
