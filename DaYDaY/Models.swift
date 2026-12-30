import Foundation
import SwiftUI
import UIKit

// MARK: - Date helpers
extension Calendar {
    static var hk: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
        c.locale = Locale(identifier: "zh_Hant_HK")
        return c
    }
}
extension Date {
    var dayStart: Date { Calendar.hk.startOfDay(for: self) }
    var key: String {
        let c = Calendar.hk.dateComponents([.year, .month, .day], from: self)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    func adding(days: Int) -> Date { Calendar.hk.date(byAdding: .day, value: days, to: self) ?? self }
    func adding(months: Int) -> Date { Calendar.hk.date(byAdding: .month, value: months, to: self) ?? self }
    static func fromKey(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return Calendar.hk.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }
}
func daysBetween(_ a: Date, _ b: Date) -> Int {
    Calendar.hk.dateComponents([.day], from: a.dayStart, to: b.dayStart).day ?? 0
}
func money(_ cents: Int) -> String {
    let sign = cents < 0 ? "-" : ""
    let v = abs(cents)
    return "\(sign)HK$\(v / 100).\(String(format: "%02d", v % 100))"
}
extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        var n: UInt64 = 0
        Scanner(string: s).scanHexInt64(&n)
        if s.count == 6 {
            self.init(red: Double((n >> 16) & 0xff) / 255, green: Double((n >> 8) & 0xff) / 255, blue: Double(n & 0xff) / 255)
        } else { self = .indigo }
    }
    /// Relative luminance 0...1 (for auto black/white text, Android parity)
    var luminance: Double {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return Double(0.2126 * r + 0.7152 * g + 0.0722 * b)
    }
    /// Black on light backgrounds, white on dark ones
    var readableTextColor: Color { luminance > 0.6 ? .black : .white }
    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - Events
enum EventKind: String, Codable, CaseIterable {
    case normal, important, todo
    var label: String { self == .important ? "★重要" : (self == .todo ? "☑代辦" : "一般") }
}
enum RepeatRule: String, Codable, CaseIterable {
    case none, daily, weekly, monthly, yearly
    var label: String {
        switch self {
        case .none: return "不重覆"
        case .daily: return "每日"
        case .weekly: return "每星期"
        case .monthly: return "每月"
        case .yearly: return "每年"
        }
    }
}
struct CalEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String = ""
    var kind: EventKind = .normal
    var done: Bool = false
    var start: Date = Date().dayStart
    var end: Date = Date().dayStart
    var hasTime: Bool = false
    var time: Date = Date()
    var location: String = ""
    var details: String = ""
    var icon: String = ""
    var imageData: Data? = nil   // v295 事件上傳圖片，跟事件入備份/雲端
    var repeatRule: RepeatRule = .none
    var repeatEnd: Date? = nil
    var reminderMinutes: Int? = nil   // v1-126 sync: minutes before start, 1...10080
    var alarmDate: Date? = nil        // v1-126 sync: separate alarm date/time (iOS = notification only)

    var durationDays: Int { max(0, daysBetween(start, end)) }
    func occurs(on date: Date) -> Bool {
        let d = date.dayStart
        if repeatRule == .none {
            return d >= start.dayStart && d <= end.dayStart
        }
        if let re = repeatEnd, d > re.dayStart { return false }
        // check if d falls inside an occurrence window
        for back in 0...durationDays {
            let occStart = d.adding(days: -back)
            if isOccurrenceStart(occStart) { return true }
        }
        return false
    }
    private func isOccurrenceStart(_ d: Date) -> Bool {
        let s = start.dayStart
        guard d >= s else { return false }
        switch repeatRule {
        case .none: return d == s
        case .daily: return true
        case .weekly: return daysBetween(s, d) % 7 == 0
        case .monthly:
            let sc = Calendar.hk.dateComponents([.day], from: s)
            let dc = Calendar.hk.dateComponents([.year, .month, .day], from: d)
            let daysInMonth = Calendar.hk.range(of: .day, in: .month, for: d)?.count ?? 30
            return dc.day == min(sc.day ?? 1, daysInMonth)
        case .yearly:
            let sc = Calendar.hk.dateComponents([.month, .day], from: s)
            let dc = Calendar.hk.dateComponents([.month, .day], from: d)
            if sc.month == 2 && sc.day == 29 && dc.month == 2 && dc.day == 28 { return true }
            return sc.month == dc.month && sc.day == dc.day
        }
    }
}

// MARK: - Anniversary (v1-126 sync)
struct Anniversary: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var date: Date = Date().dayStart
    var icon: String = "🎂"
    var repeatMonthly: Bool = false   // false = yearly (birthday style), true = every month
    var showCountdown: Bool = true
    var reminderMinutes: Int? = nil   // minutes before 09:00 on the day; nil = no reminder

    /// Does it fall on this day (yearly by month/day, monthly by day-of-month)?
    func occurs(on day: Date) -> Bool {
        let a = Calendar.hk.dateComponents([.month, .day], from: date)
        let b = Calendar.hk.dateComponents([.year, .month, .day], from: day)
        if repeatMonthly {
            let dim = Calendar.hk.range(of: .day, in: .month, for: day)?.count ?? 30
            return b.day == min(a.day ?? 1, dim)
        }
        if a.month == 2 && a.day == 29 && b.month == 2 && b.day == 28 {
            let leap = Calendar.hk.range(of: .day, in: .month,
                        for: Calendar.hk.date(from: DateComponents(year: b.year, month: 2, day: 1)) ?? day)?.count == 29
            if !leap { return true }
        }
        return a.month == b.month && a.day == b.day
    }
    /// Next occurrence on/after `from` (day granularity)
    func nextDate(from: Date = Date()) -> Date {
        var d = from.dayStart
        for _ in 0..<400 {
            if occurs(on: d) { return d }
            d = d.adding(days: 1)
        }
        return d
    }
    func daysUntil(from: Date = Date()) -> Int { daysBetween(from, nextDate(from: from)) }
    var countdownText: String {
        let n = daysUntil()
        if n == 0 { return "今日" }
        if n == 1 { return "聽日" }
        return "仲有\(n)日"
    }
}
extension Anniversary {
    private enum CodingKeys: String, CodingKey {
        case id, name, date, icon, repeatMonthly, showCountdown, reminderMinutes
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Anniversary()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? d.id
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? d.date
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? d.icon
        repeatMonthly = try c.decodeIfPresent(Bool.self, forKey: .repeatMonthly) ?? d.repeatMonthly
        showCountdown = try c.decodeIfPresent(Bool.self, forKey: .showCountdown) ?? d.showCountdown
        reminderMinutes = try c.decodeIfPresent(Int.self, forKey: .reminderMinutes)
    }
}

// MARK: - Diary photo (v1-126 sync; transform mirrors Android v1-120/121)
struct DiaryPhoto: Identifiable, Codable, Equatable {
    var id = UUID()
    var imageData: Data = Data()
    var scale: Double = 1
    var rotation: Double = 0      // degrees
    var offsetX: Double = 0
    var offsetY: Double = 0
    var opacity: Double = 1
}
extension DiaryPhoto {
    private enum CodingKeys: String, CodingKey {
        case id, imageData, scale, rotation, offsetX, offsetY, opacity
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = DiaryPhoto()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? d.id
        imageData = try c.decodeIfPresent(Data.self, forKey: .imageData) ?? d.imageData
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? d.scale
        rotation = try c.decodeIfPresent(Double.self, forKey: .rotation) ?? d.rotation
        offsetX = try c.decodeIfPresent(Double.self, forKey: .offsetX) ?? d.offsetX
        offsetY = try c.decodeIfPresent(Double.self, forKey: .offsetY) ?? d.offsetY
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? d.opacity
    }
}

// MARK: - Money
struct Expense: Identifiable, Codable, Equatable {
    var id = UUID()
    var date: Date = Date().dayStart
    var amountCents: Int = 0
    var isIncome: Bool = false
    var category: String = ""
    var catEmoji: String = ""   // v1-49: emoji snapshot, survives custom-category deletion
    var note: String = ""
}
// Backward-compatible: pre v1-49 records have no catEmoji
extension Expense {
    private enum CodingKeys: String, CodingKey { case id, date, amountCents, isIncome, category, catEmoji, note }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Expense()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? d.id
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? d.date
        amountCents = try c.decodeIfPresent(Int.self, forKey: .amountCents) ?? d.amountCents
        isIncome = try c.decodeIfPresent(Bool.self, forKey: .isIncome) ?? d.isIncome
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? d.category
        catEmoji = try c.decodeIfPresent(String.self, forKey: .catEmoji) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? d.note
    }
}
// v1-49 custom expense category: own name + emoji icon
struct CustomCategory: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var emoji: String = "📌"
    var scope: Int = 0   // 0 expense only, 1 income only, 2 both
    var label: String { emoji + name }
}
struct ShoppingItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var qty: Int = 1
    var priceCents: Int = 0
    var bought: Bool = false
    var recorded: Bool = false
}
struct FixedItem: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var amountCents: Int = 0
}
struct PayRow: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var amountCents: Int = 0
    var isDeduction: Bool = false
}
struct PaySettings: Codable, Equatable {
    var monthlySalaryCents: Int = 0
    var otRateCents: Int = 0
    var otHours: Double = 0
    var shiftPayCents: [String: Int] = [:]
    var customRows: [PayRow] = []
    var budgetCapCents: Int = 0
}

// MARK: - Settings
struct CustomShift: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String = ""
    var colorHex: String = "#0E9594"
}
/// v1-289 逐頁背景（跟 Android v1-82/92）：mode 0=預設 1=上載圖片
/// 2=純色 3=跟系統配色；pool=上載相池（最多12張，Documents檔名）。
struct PageBackground: Codable, Equatable {
    var mode: Int = 0
    var colorHex: String = "#F3F5FB"
    var imageName: String = ""
    var pool: [String] = []
    var followHome: Bool = true     // 非主頁：唔設定就跟隨主頁背景
    var randomUpload: Bool = false  // 每次開App隨機用上載背景
}
extension PageBackground {
    private enum CodingKeys: String, CodingKey {
        case mode, colorHex, imageName, pool, followHome, randomUpload
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PageBackground()
        mode = try c.decodeIfPresent(Int.self, forKey: .mode) ?? d.mode
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? d.colorHex
        imageName = try c.decodeIfPresent(String.self, forKey: .imageName) ?? d.imageName
        pool = try c.decodeIfPresent([String].self, forKey: .pool) ?? d.pool
        followHome = try c.decodeIfPresent(Bool.self, forKey: .followHome) ?? d.followHome
        randomUpload = try c.decodeIfPresent(Bool.self, forKey: .randomUpload) ?? d.randomUpload
    }
}

struct AppSettings: Codable, Equatable {
    var shiftStart: Date = Date().dayStart
    var sequence: [String] = ["A", "P", "N", "O"]
    var shiftColors: [String: String] = ["A": "#F59E0B", "P": "#3B82F6", "N": "#8B5CF6", "O": "#22C55E"]
    var customShifts: [CustomShift] = []
    var overrides: [String: String] = [:]          // dateKey -> shift name
    var holidayMode: Int = 0                        // fresh install: off (Android v1-115+); old saves missing key decode as 1
    var holidayCountry: String = "HK"               // v1-46: HK/TW/CN/SG/US/GB/CA/AU
    var themeHex: String = "#000000"                // fresh install: black-on-white (Android v1-101+)
    var language: String = "yue"                    // yue / hant / hans / en
    var languageChosen: Bool = false                // v1-46: first-launch language picker done
    var weekStart: Int = 1                          // 1 = Sunday ... 7 = Saturday
    var showLunar: Bool = false
    var weatherDistrict: String = "油尖旺"
    var adsRemoved: Bool = false
    // v1-126 sync (shared schema)
    var shiftEnabled: Bool = false                  // fresh install: no shift display; old saves decode true
    var softHex: String = "#F3F4F6"
    var backgroundHex: String = "#FFFFFF"
    var savedColorTrios: [[String]] = []            // saved [theme, soft, background] trios
    var uiScale: Double = 1                         // 0.8...2.0
    var homeAlpha: Double = 1                       // home UI transparency, floor 0.2 in UI
    var shiftAlpha: Double = 0.49                   // shift colour transparency (Android default 49%)
    var shiftDisplayMode: Int = 1                   // 1 circle, 2 whole-cell+char, 3 whole-cell no char, 4 pure shift
    var defaultHomeMode: String = "month"           // today / week / month / year
    var autoTextColor: Bool = true
    var weatherEffects: Bool = true
    var appLockEnabled: Bool = false
    var testModeFree: Bool = true
    var referralCode: String = ""
    var referralQualified: Int = 0
    var fluorescentEnabled: Bool = false
    var fluorescentHex: String = "#39FF14"
    var shiftDisplayNames: [String: String] = [:]   // shift name -> display name (rename)
    var backgroundImageName: String = ""            // v1-274 背景相檔名(Documents)
    var backgroundImageAlpha: Double = 0.35         // 背景相不透明度
    var shiftAlarms: [String: String] = [:]         // 班次 -> "HH:mm|提早分鐘" 空=無
    // v1-289 逐頁背景：key = home/settings/money/diary/memo
    var pageBackgrounds: [String: PageBackground] = [:]
    var bgShareAll: Bool = false                    // 共用全部背景
    var bgRandomTheme: Bool = false                 // 每次開啟隨機主題背景（主頁）
    // v1-289 推薦後台（跟 Android referral_*_v1_66/71）
    var referralEnteredCode: String = ""            // 入咗嘅朋友邀請碼
    var referralCodeRegistered: Bool = false
    var referralCodeRecovered: Bool = false
    var referralLastReport: String = ""             // yyyy-MM-dd
    var referralMyDays: [String] = []               // 已上報日子
    var deviceFallbackId: String = ""               // identifierForVendor 攞唔到先用
    var pinchSensitivity291: Double = 1
    var cloudAutoUploadGoogle295: Bool = false   // v295 自動上傳開關（預設關，唔偷偷上傳）
    var cloudAutoUploadDropbox295: Bool = false             // v1-291 放大縮細靈敏度 0.5...2.0,1=舊觸感
}

// Backward-compatible decoding: old saved data (pre v1-46) lacks new keys.
// Missing languageChosen means an existing user -> treat as already chosen,
// so they are NOT prompted again. Fresh installs use the default (false).
extension AppSettings {
    private enum CodingKeys: String, CodingKey {
        case shiftStart, sequence, shiftColors, customShifts, overrides, holidayMode,
             holidayCountry, themeHex, language, languageChosen, weekStart, showLunar,
             weatherDistrict, adsRemoved, shiftEnabled, softHex, backgroundHex,
             savedColorTrios, uiScale, homeAlpha, shiftAlpha, shiftDisplayMode,
             defaultHomeMode, autoTextColor, weatherEffects, appLockEnabled,
             testModeFree, referralCode, referralQualified, fluorescentEnabled,
             fluorescentHex, shiftDisplayNames, backgroundImageName,
             backgroundImageAlpha, shiftAlarms, pageBackgrounds, bgShareAll,
             bgRandomTheme, referralEnteredCode, referralCodeRegistered,
             referralCodeRecovered, referralLastReport, referralMyDays,
             deviceFallbackId, pinchSensitivity291, cloudAutoUploadGoogle295, cloudAutoUploadDropbox295
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        shiftStart = try c.decodeIfPresent(Date.self, forKey: .shiftStart) ?? d.shiftStart
        sequence = try c.decodeIfPresent([String].self, forKey: .sequence) ?? d.sequence
        shiftColors = try c.decodeIfPresent([String: String].self, forKey: .shiftColors) ?? d.shiftColors
        customShifts = try c.decodeIfPresent([CustomShift].self, forKey: .customShifts) ?? d.customShifts
        overrides = try c.decodeIfPresent([String: String].self, forKey: .overrides) ?? d.overrides
        holidayMode = try c.decodeIfPresent(Int.self, forKey: .holidayMode) ?? 1   // old user: was on
        shiftEnabled = try c.decodeIfPresent(Bool.self, forKey: .shiftEnabled) ?? true  // old user: shifts were shown
        holidayCountry = try c.decodeIfPresent(String.self, forKey: .holidayCountry) ?? d.holidayCountry
        themeHex = try c.decodeIfPresent(String.self, forKey: .themeHex) ?? "#4F46E5"  // pre-existing field; keep old look if absent
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? d.language
        languageChosen = try c.decodeIfPresent(Bool.self, forKey: .languageChosen) ?? true
        weekStart = try c.decodeIfPresent(Int.self, forKey: .weekStart) ?? d.weekStart
        showLunar = try c.decodeIfPresent(Bool.self, forKey: .showLunar) ?? d.showLunar
        weatherDistrict = try c.decodeIfPresent(String.self, forKey: .weatherDistrict) ?? d.weatherDistrict
        adsRemoved = try c.decodeIfPresent(Bool.self, forKey: .adsRemoved) ?? d.adsRemoved
        softHex = try c.decodeIfPresent(String.self, forKey: .softHex) ?? d.softHex
        backgroundHex = try c.decodeIfPresent(String.self, forKey: .backgroundHex) ?? d.backgroundHex
        savedColorTrios = try c.decodeIfPresent([[String]].self, forKey: .savedColorTrios) ?? d.savedColorTrios
        uiScale = try c.decodeIfPresent(Double.self, forKey: .uiScale) ?? d.uiScale
        homeAlpha = try c.decodeIfPresent(Double.self, forKey: .homeAlpha) ?? d.homeAlpha
        shiftAlpha = try c.decodeIfPresent(Double.self, forKey: .shiftAlpha) ?? d.shiftAlpha
        shiftDisplayMode = try c.decodeIfPresent(Int.self, forKey: .shiftDisplayMode) ?? d.shiftDisplayMode
        defaultHomeMode = try c.decodeIfPresent(String.self, forKey: .defaultHomeMode) ?? d.defaultHomeMode
        autoTextColor = try c.decodeIfPresent(Bool.self, forKey: .autoTextColor) ?? d.autoTextColor
        weatherEffects = try c.decodeIfPresent(Bool.self, forKey: .weatherEffects) ?? d.weatherEffects
        appLockEnabled = try c.decodeIfPresent(Bool.self, forKey: .appLockEnabled) ?? d.appLockEnabled
        testModeFree = try c.decodeIfPresent(Bool.self, forKey: .testModeFree) ?? d.testModeFree
        referralCode = try c.decodeIfPresent(String.self, forKey: .referralCode) ?? d.referralCode
        referralQualified = try c.decodeIfPresent(Int.self, forKey: .referralQualified) ?? d.referralQualified
        fluorescentEnabled = try c.decodeIfPresent(Bool.self, forKey: .fluorescentEnabled) ?? d.fluorescentEnabled
        fluorescentHex = try c.decodeIfPresent(String.self, forKey: .fluorescentHex) ?? d.fluorescentHex
        shiftDisplayNames = try c.decodeIfPresent([String: String].self, forKey: .shiftDisplayNames) ?? d.shiftDisplayNames
        backgroundImageName = try c.decodeIfPresent(String.self, forKey: .backgroundImageName) ?? d.backgroundImageName
        backgroundImageAlpha = try c.decodeIfPresent(Double.self, forKey: .backgroundImageAlpha) ?? d.backgroundImageAlpha
        shiftAlarms = try c.decodeIfPresent([String: String].self, forKey: .shiftAlarms) ?? d.shiftAlarms
        pageBackgrounds = try c.decodeIfPresent([String: PageBackground].self, forKey: .pageBackgrounds) ?? d.pageBackgrounds
        bgShareAll = try c.decodeIfPresent(Bool.self, forKey: .bgShareAll) ?? d.bgShareAll
        bgRandomTheme = try c.decodeIfPresent(Bool.self, forKey: .bgRandomTheme) ?? d.bgRandomTheme
        referralEnteredCode = try c.decodeIfPresent(String.self, forKey: .referralEnteredCode) ?? d.referralEnteredCode
        referralCodeRegistered = try c.decodeIfPresent(Bool.self, forKey: .referralCodeRegistered) ?? d.referralCodeRegistered
        referralCodeRecovered = try c.decodeIfPresent(Bool.self, forKey: .referralCodeRecovered) ?? d.referralCodeRecovered
        referralLastReport = try c.decodeIfPresent(String.self, forKey: .referralLastReport) ?? d.referralLastReport
        referralMyDays = try c.decodeIfPresent([String].self, forKey: .referralMyDays) ?? d.referralMyDays
        deviceFallbackId = try c.decodeIfPresent(String.self, forKey: .deviceFallbackId) ?? d.deviceFallbackId
        pinchSensitivity291 = try c.decodeIfPresent(Double.self, forKey: .pinchSensitivity291) ?? d.pinchSensitivity291
        cloudAutoUploadGoogle295 = try c.decodeIfPresent(Bool.self, forKey: .cloudAutoUploadGoogle295) ?? d.cloudAutoUploadGoogle295
        cloudAutoUploadDropbox295 = try c.decodeIfPresent(Bool.self, forKey: .cloudAutoUploadDropbox295) ?? d.cloudAutoUploadDropbox295
        // v1-289 舊背景遷移：舊備份得 backgroundImageName/backgroundHex，
        // 主頁背景照用返，舊上載相入池做第一張，唔會唔見。
        if pageBackgrounds["home"] == nil {
            var home = PageBackground()
            home.followHome = false
            home.colorHex = backgroundHex
            if !backgroundImageName.isEmpty {
                home.mode = 1
                home.imageName = backgroundImageName
                home.pool = [backgroundImageName]
            }
            pageBackgrounds["home"] = home
        }
    }
}

struct AppData: Codable {
    var events: [CalEvent] = []
    var diary: [String: String] = [:]
    var expenses: [Expense] = []
    var customCategories: [CustomCategory] = []   // v1-49
    var shopping: [ShoppingItem] = []
    var fixed: [FixedItem] = []
    var pay: PaySettings = PaySettings()
    var settings: AppSettings = AppSettings()
    var anniversaries: [Anniversary] = []              // v1-126 sync
    var diaryPhotos: [String: [DiaryPhoto]] = [:]      // v1-126 sync: dateKey -> photos
    var exportedAtMs: Double = 0                        // v1-276 雲端雙檔揀新用
}

// MARK: - HK holidays 2026-2027 (name, isStatutory)
let hkHolidays: [String: (String, Bool)] = [
    "2026-01-01": ("一月一日", true), "2026-02-17": ("農曆年初一", true),
    "2026-02-18": ("農曆年初二", true), "2026-02-19": ("農曆年初三", true),
    "2026-04-03": ("耶穌受難節", false), "2026-04-04": ("耶穌受難節翌日", false),
    "2026-04-06": ("清明節翌日", true), "2026-04-07": ("復活節星期一翌日", true),
    "2026-05-01": ("勞動節", true), "2026-05-25": ("佛誕翌日", true),
    "2026-06-19": ("端午節", true), "2026-07-01": ("香港特別行政區成立紀念日", true),
    "2026-09-26": ("中秋節翌日", true), "2026-10-01": ("國慶日", true),
    "2026-10-19": ("重陽節翌日", true), "2026-12-25": ("聖誕節", true),
    "2026-12-26": ("聖誕節後第一個周日", true),
    "2027-01-01": ("一月一日", true), "2027-02-06": ("農曆年初一", true),
    "2027-02-08": ("農曆年初三", true), "2027-02-09": ("農曆年初四", true),
    "2027-03-26": ("耶穌受難節", false), "2027-03-27": ("耶穌受難節翌日", false),
    "2027-03-29": ("復活節星期一", true), "2027-04-05": ("清明節", true),
    "2027-05-01": ("勞動節", true), "2027-05-13": ("佛誕", true),
    "2027-06-09": ("端午節", true), "2027-07-01": ("香港特別行政區成立紀念日", true),
    "2027-09-16": ("中秋節翌日", true), "2027-10-01": ("國慶日", true),
    "2027-10-08": ("重陽節", true), "2027-12-25": ("聖誕節", true),
    "2027-12-27": ("聖誕節後第一個周日", true),
]

// MARK: - 18 districts (name, lat, lon)
let hkDistricts: [(String, Double, Double)] = [
    ("中西區", 22.2849, 114.1517), ("灣仔", 22.2770, 114.1732),
    ("東區", 22.2840, 114.2200), ("南區", 22.2470, 114.1580),
    ("油尖旺", 22.3118, 114.1700), ("深水埗", 22.3302, 114.1622),
    ("九龍城", 22.3282, 114.1915), ("黃大仙", 22.3420, 114.1930),
    ("觀塘", 22.3120, 114.2260), ("荃灣", 22.3717, 114.1140),
    ("屯門", 22.3915, 113.9770), ("元朗", 22.4445, 114.0222),
    ("北區", 22.5010, 114.1280), ("大埔", 22.4500, 114.1680),
    ("西貢", 22.3817, 114.2730), ("沙田", 22.3872, 114.1950),
    ("葵青", 22.3560, 114.1270), ("離島", 22.2640, 113.9460),
]

let expenseCategories = ["🍜飲食", "🚗交通", "🛍️購物", "🎮娛樂", "🏥醫療", "🏠住宿", "💼工作", "📚學習", "📌其他"]
let incomeCategories = ["💰收入", "💼工作", "📌其他"]
let eventIcons = ["", "work", "meeting", "birthday", "date", "travel", "sport", "medical", "shopping", "food", "rest", "important", "family", "study", "money", "other"]

// Backward-compatible: pre v1-49 saves have no customCategories
extension AppData {
    private enum CodingKeys: String, CodingKey {
        case events, diary, expenses, customCategories, shopping, fixed, pay, settings,
             anniversaries, diaryPhotos, exportedAtMs
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppData()
        events = try c.decodeIfPresent([CalEvent].self, forKey: .events) ?? d.events
        diary = try c.decodeIfPresent([String: String].self, forKey: .diary) ?? d.diary
        expenses = try c.decodeIfPresent([Expense].self, forKey: .expenses) ?? d.expenses
        customCategories = try c.decodeIfPresent([CustomCategory].self, forKey: .customCategories) ?? []
        shopping = try c.decodeIfPresent([ShoppingItem].self, forKey: .shopping) ?? d.shopping
        fixed = try c.decodeIfPresent([FixedItem].self, forKey: .fixed) ?? d.fixed
        pay = try c.decodeIfPresent(PaySettings.self, forKey: .pay) ?? d.pay
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? d.settings
        anniversaries = try c.decodeIfPresent([Anniversary].self, forKey: .anniversaries) ?? []
        diaryPhotos = try c.decodeIfPresent([String: [DiaryPhoto]].self, forKey: .diaryPhotos) ?? [:]
        exportedAtMs = try c.decodeIfPresent(Double.self, forKey: .exportedAtMs) ?? 0
    }
}

// v1-49 helpers: first emoji grapheme from user input; event icon display
func firstEmoji(_ text: String) -> String {
    for ch in text {
        if ch.unicodeScalars.contains(where: { $0.properties.isEmoji && $0.value > 0x238C }) {
            return String(ch)
        }
    }
    return ""
}
// v295 Android 圖示存英文代號（money/sport…），iOS 以前原字顯示
// 先會出 m…/sport。照 Android PRESETS 表轉返圖案，未知英文代號
// 一律出📌，永遠唔出英文縮寫。
let presetIconEmoji295: [String: String] = [
    "work": "💼", "meeting": "🤝", "birthday": "🎂", "date": "💕",
    "travel": "✈️", "sport": "🏃", "medical": "🏥", "shopping": "🛍️",
    "food": "🍜", "rest": "😴", "important": "⭐", "family": "👨‍👩‍👧",
    "study": "📚", "money": "💰", "other": "📌",
]
let presetIconLabel295: [String: String] = [
    "": "無圖示", "work": "工作", "meeting": "會議", "birthday": "生日",
    "date": "約會", "travel": "旅行", "sport": "運動", "medical": "醫療",
    "shopping": "購物", "food": "食飯", "rest": "休息", "important": "重要",
    "family": "家人", "study": "學習", "money": "財務", "other": "其他",
]
func presetIconDisplay295(_ raw: String) -> String {
    if raw.hasPrefix("emoji:") { return String(raw.dropFirst(6)) }
    if let e = presetIconEmoji295[raw] { return e }
    if raw.isEmpty { return "" }
    // 純英文/數字代號唔係圖案，唔好原字出街
    if raw.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) {
        return "📌"
    }
    return raw
}
extension CalEvent {
    var iconDisplay: String { presetIconDisplay295(icon) }
}
extension Anniversary {
    var iconDisplay295: String {
        let d = presetIconDisplay295(icon)
        return d.isEmpty ? "🎂" : d
    }
}

// MARK: - Voice / text routing parser (v1-124/125/126 sync)
// Input is dictated or typed text (廣東話/普通話/英文). Prefill only:
// nothing is saved until the user confirms in the UI.
enum VoiceRouteKind: String, CaseIterable {
    case event, expense, anniversary, ambiguous
    var label: String {
        switch self {
        case .event: return "📅事件"
        case .expense: return "🧮記數"
        case .anniversary: return "🎂紀念日"
        case .ambiguous: return "入邊樣？"
        }
    }
}
struct ParsedVoiceInput: Equatable {
    var kind: VoiceRouteKind = .ambiguous
    var title: String = ""
    var date: Date = Date().dayStart
    var hasTime: Bool = false
    var time: Date = Date()
    var amountCents: Int = 0
    var isIncome: Bool = false
    var raw: String = ""
}

private func voiceRegex(_ pattern: String, in text: String) -> [String] {
    guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
    let range = NSRange(text.startIndex..., in: text)
    guard let m = re.firstMatch(in: text, range: range) else { return [] }
    return (0..<m.numberOfRanges).map { i in
        guard let r = Range(m.range(at: i), in: text) else { return "" }
        return String(text[r])
    }
}

func parseVoiceInput(_ rawInput: String, reference: Date = Date()) -> ParsedVoiceInput {
    var out = ParsedVoiceInput()
    out.raw = rawInput
    let text = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
    let lower = text.lowercased()
    var work = text

    // --- date phrases ---
    var date = reference.dayStart
    let cal = Calendar.hk
    if text.contains("後日") || lower.contains("day after tomorrow") {
        date = date.adding(days: 2)
    } else if text.contains("聽日") || text.contains("听日") || text.contains("明日")
                || text.contains("明天") || lower.contains("tomorrow") {
        date = date.adding(days: 1)
    } else if text.contains("今日") || text.contains("今天") || lower.contains("today") {
        date = reference.dayStart
    } else {
        let md = voiceRegex("(\\d{1,2})\\s*月\\s*(\\d{1,2})\\s*[日號号]?", in: text)
        if md.count == 3, let mo = Int(md[1]), let dy = Int(md[2]),
           (1...12).contains(mo), (1...31).contains(dy) {
            let y = cal.component(.year, from: reference)
            if let d = cal.date(from: DateComponents(year: y, month: mo, day: dy)) {
                date = d < reference.dayStart ? (cal.date(from: DateComponents(year: y + 1, month: mo, day: dy)) ?? d) : d
            }
            work = work.replacingOccurrences(of: md[0], with: " ")
        } else {
            let wdMap: [(String, Int)] = [("星期日", 1), ("星期天", 1), ("禮拜日", 1),
                                           ("星期一", 2), ("星期二", 3), ("星期三", 4),
                                           ("星期四", 5), ("星期五", 6), ("星期六", 7),
                                           ("禮拜一", 2), ("禮拜二", 3), ("禮拜三", 4),
                                           ("禮拜四", 5), ("禮拜五", 6), ("禮拜六", 7)]
            for (word, weekday) in wdMap where text.contains(word) {
                var d = reference.dayStart
                for _ in 0..<7 {
                    d = d.adding(days: 1)
                    if cal.component(.weekday, from: d) == weekday { break }
                }
                date = d
                work = work.replacingOccurrences(of: word, with: " ")
                break
            }
        }
    }
    for w in ["今日", "今天", "聽日", "听日", "明日", "明天", "後日"] {
        work = work.replacingOccurrences(of: w, with: " ")
    }
    out.date = date

    // --- time phrase: 下午3點 / 15:30 / 3pm ---
    let hm = voiceRegex("(\\d{1,2})\\s*[:：]\\s*(\\d{2})", in: text)
    let oc = voiceRegex("(上午|下午|夜晚|晚上|朝早|am|pm)?\\s*(\\d{1,2})\\s*[點点時时]\\s*(半|\\d{1,2}\\s*分)?", in: lower)
    if hm.count == 3, let h = Int(hm[1]), let mi = Int(hm[2]), h < 24, mi < 60 {
        out.hasTime = true
        out.time = cal.date(bySettingHour: h, minute: mi, second: 0, of: date) ?? date
        work = work.replacingOccurrences(of: hm[0], with: " ")
    } else if oc.count == 4, let h0 = Int(oc[2]), h0 <= 23 {
        var h = h0
        if (oc[1] == "下午" || oc[1] == "夜晚" || oc[1] == "晚上" || oc[1] == "pm") && h < 12 { h += 12 }
        let mi = oc[3] == "半" ? 30 : (Int(oc[3].filter { $0.isNumber }) ?? 0)
        out.hasTime = true
        out.time = cal.date(bySettingHour: h, minute: mi, second: 0, of: date) ?? date
    }

    // --- amount: $120 / 120蚊 / 120元 / 120 dollars ---
    var amountCents = 0
    // prefer a number tied to a currency marker (買咗3件衫120蚊 -> 120, not 3)
    var am = voiceRegex("(?:HK\\$|\\$)\\s*(\\d+(?:\\.\\d{1,2})?)", in: lower)
    if am.count != 2 {
        am = voiceRegex("(\\d+(?:\\.\\d{1,2})?)\\s*(?:蚊|元|塊|块|dollars?|hkd)", in: lower)
    }
    if am.count != 2 {
        am = voiceRegex("(\\d+(?:\\.\\d{1,2})?)", in: lower)
    }
    let moneyWords = ["蚊", "元", "塊", "块", "$", "dollar", "hkd", "支出", "使咗", "使左", "洗咗",
                      "買", "买", "食咗", "食左", "俾咗", "俾左", "畀咗", "收入", "人工", "賺", "赚", "收咗", "收左"]
    let hasMoneyWord = moneyWords.contains { lower.contains($0) }
    if hasMoneyWord, am.count == 2, let v = Double(am[1]), v > 0 {
        amountCents = Int((v * 100).rounded())
    }
    out.amountCents = amountCents
    out.isIncome = ["收入", "人工", "賺", "赚", "收咗", "收左"].contains { text.contains($0) }

    // --- routing signals ---
    let annivWords = ["紀念日", "纪念日", "生日", "anniversary", "birthday"]
    let eventWords = ["事件", "提醒", "約", "约", "開會", "开会", "會議", "会议", "覆診", "复诊",
                      "面試", "面试", "考試", "考试", "去旅行", "event", "meeting", "remind"]
    let isAnniv = annivWords.contains { lower.contains($0) }
    let isExpense = amountCents > 0
    // a bare time counts as an event signal only if nothing else claimed it
    let isEvent = eventWords.contains { lower.contains($0) }
        || (out.hasTime && !isAnniv && !isExpense)
    let signals = [isAnniv, isEvent, isExpense].filter { $0 }.count
    if signals != 1 {
        out.kind = .ambiguous   // none or conflicting -> ask 入邊樣？
    } else if isAnniv {
        out.kind = .anniversary
    } else if isExpense {
        out.kind = .expense
    } else {
        out.kind = .event
    }

    // --- title: strip routing / money / date words ---
    var title = work
    for w in annivWords + eventWords + ["加", "新增", "幫我", "帮我", "記低", "记低", "記數", "记数"] {
        title = title.replacingOccurrences(of: w, with: " ")
    }
    if amountCents > 0 {
        title = title.replacingOccurrences(of: "(?:HK\\$|\\$)?\\s*\\d+(?:\\.\\d{1,2})?\\s*(?:蚊|元|塊|块|dollars?|hkd)?",
                                           with: " ", options: .regularExpression)
    }
    title = title.replacingOccurrences(
        of: "(上午|下午|夜晚|晚上|朝早)?\\s*\\d{1,2}\\s*[點点時时](半|\\d{1,2}\\s*分)?",
        with: " ", options: .regularExpression)
    title = title.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)
    out.title = title.isEmpty ? text : title
    return out
}

// v1-289 逐頁背景共用 View：跟 Store.backgroundConfig(for:) 實際設定
// （共用全部／跟隨主頁已喺 Store 解析好）。其他頁用法：
//   ZStack { PageBackgroundView(page: .money); 內容 }
struct PageBackgroundView: View {
    @EnvironmentObject var store: Store
    @Environment(\.colorScheme) private var colorScheme
    var page: BgPage = .home
    var body: some View {
        let cfg = store.backgroundConfig(for: page)
        ZStack {
            baseColor(cfg)
                .opacity(store.data.settings.homeAlpha)
            if cfg.mode == 1, let url = store.backgroundImageURL(for: page),
               let img = UIImage(contentsOfFile: url.path) {
                GeometryReader { geo in
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .opacity(store.data.settings.backgroundImageAlpha)
                }
                // 洗淡少少，上面啲卡片同字先睇得清
                Color.white.opacity(0.30)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
    private func baseColor(_ cfg: PageBackground) -> Color {
        switch cfg.mode {
        case 2: return Color(hex: cfg.colorHex)
        case 3: return colorScheme == .dark ? Color(hex: "#121826") : Color(hex: "#F3F5FB")
        default: return Color(hex: store.data.settings.backgroundHex)
        }
    }
}
// v1-288 主頁背景共用（保留舊名，其他頁未改都照用得）
struct HomeBackground288: View {
    var body: some View { PageBackgroundView(page: .home) }
}
// v295 橫額廣告預留位：正式上架先連真廣告，而家只係標明「廣告」
// 嘅預留框，唔連 AdMob、唔扮有廣告。免廣告用戶唔顯示。
struct BannerAdPlaceholder295: View {
    @EnvironmentObject var store: Store
    var body: some View {
        if !store.adsRemovedEffective {
            HStack {
                Text("廣告").font(.caption2.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Color.yellow.opacity(0.85))
                    .foregroundColor(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                Spacer()
                Text("橫額廣告預留位").font(.caption).foregroundColor(.secondary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: 50)
            .background(Color(.secondarySystemBackground).opacity(0.92))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.35)))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .accessibilityLabel("廣告預留位")
        }
    }
}
extension View {
    /// v1-288 List底透明露出主頁背景,行卡半透明。
    func homeList288() -> some View {
        self.scrollContentBackground(.hidden)
            .listRowBackground(Color(.systemBackground).opacity(0.88))
    }
}
