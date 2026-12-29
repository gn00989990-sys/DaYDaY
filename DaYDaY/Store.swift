import Foundation
import SwiftUI
import UserNotifications

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { save() }
    }
    private var loading = true

    init() {
        if let loaded = Self.loadFromDisk() {
            data = loaded
        } else {
            data = AppData()
        }
        loading = false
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
    }
    func exportData() -> Data? {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? enc.encode(data)
    }
    func importData(_ raw: Data) -> Bool {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard let decoded = try? dec.decode(AppData.self, from: raw) else { return false }
        data = decoded
        rescheduleAll()
        return true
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
        var names = data.settings.sequence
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
    /// v1-274 班次鬧鐘(Android v1-258~269對齊):每班次時間+提早,
    /// 跟更表排未來60日本地通知。iOS唔可以全屏響鈴,靜音/專注可靜咗。
    func scheduleShiftAlarms() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map(\.identifier).filter { $0.hasPrefix("shift-alarm-") }
            center.removePendingNotificationRequests(withIdentifiers: old)
            let alarms = self.data.settings.shiftAlarms
            guard !alarms.isEmpty else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                guard granted else { return }
                let cal = Calendar.hk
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
                    let content = UNMutableNotificationContent()
                    content.title = "⏰ DaYDaY \(self.shiftLabel(name))班"
                    content.body = early > 0 ? "提早\(early)分鐘提醒" : "班次鬧鐘"
                    content.sound = .default
                    let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                    center.add(UNNotificationRequest(
                        identifier: "shift-alarm-\(day.key)-\(name)",
                        content: content,
                        trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
                }
            }
        }
    }
    var backgroundImageURL: URL? {
        let n = data.settings.backgroundImageName
        guard !n.isEmpty else { return nil }
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(n)
    }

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
            content.title = a.icon + a.name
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
