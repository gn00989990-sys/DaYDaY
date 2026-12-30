import SwiftUI
import UIKit
import CryptoKit

/// v1-289 推薦後台（跟 Android v1-66/71 同一 Firebase，Firestore REST 唔加 SDK）。
/// 資料：codes/{code}={owner,created}；
/// redemptions/{code_deviceHash}={code,device,days,updated}。欄位同
/// Android 完全一致，唔加額外欄位。只上傳裝置雜湊同日期，冇個人資料。
/// 離線/後台失敗一律老實回報，唔扮成功。
@MainActor
enum ReferralService {
    private static let fsBase =
        "https://firestore.googleapis.com/v1/projects/dayday-1c51e"
        + "/databases/(default)/documents"
    // API key 係 app 公開設定（同 Android 一樣），唔係密碼
    private static let fsKey = "AIzaSyBluP6pa3rB6iiEV3aD3T0SVkK2KZQWJ9w"

    // MARK: 裝置識別
    /// SHA-256("dayday-referral-v1:" + identifierForVendor)，只上傳雜湊
    static func deviceHash(store: Store) -> String {
        var id = UIDevice.current.identifierForVendor?.uuidString ?? ""
        if id.isEmpty {
            id = store.data.settings.deviceFallbackId
            if id.isEmpty {
                id = UUID().uuidString
                store.data.settings.deviceFallbackId = id
            }
        }
        return SHA256.hash(data: Data(("dayday-referral-v1:" + id).utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    // MARK: 邀請碼
    nonisolated static func isValidCode(_ code: String) -> Bool {
        guard code.hasPrefix("DAYDAY-"), code.count == 13 else { return false }
        return code.dropFirst(7).allSatisfy { $0.isLetter || $0.isNumber }
            && code.dropFirst(7).allSatisfy { !$0.isLowercase }
    }
    nonisolated static func normalize(_ raw: String) -> String? {
        var input = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased().replacingOccurrences(of: " ", with: "")
        if !input.hasPrefix("DAYDAY-") { input = "DAYDAY-" + input }
        return isValidCode(input) ? input : nil
    }
    nonisolated private static func makeCode() -> String {
        let chars = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return "DAYDAY-" + String((0..<6).map { _ in chars.randomElement() ?? "A" })
    }
    /// 自己個碼；舊 iOS 8 位無前綴碼唔啱 Android 格式，重新產生
    static func ownCode(store: Store) -> String {
        let cur = store.data.settings.referralCode
        if isValidCode(cur) { return cur }
        let code = makeCode()
        store.data.settings.referralCode = code
        store.data.settings.referralCodeRegistered = false
        store.data.settings.referralCodeRecovered = false
        return code
    }

    // MARK: Firestore REST
    /// 回傳 (HTTP status, JSON object)；網絡失敗 status=-1
    private static func fsRequest(_ method: String, _ path: String,
                                  body: [String: Any]? = nil) async -> (Int, [String: Any]) {
        let sep = path.contains("?") ? "&" : "?"
        guard let url = URL(string: fsBase + path + sep + "key=" + fsKey) else { return (-1, [:]) }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return (-1, [:]) }
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        return (http.statusCode, obj)
    }
    private static func fsRunQuery(_ body: [String: Any]) async -> (Int, [[String: Any]]) {
        let sep = "?"
        guard let url = URL(string: fsBase + ":runQuery" + sep + "key=" + fsKey) else { return (-1, []) }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return (-1, []) }
        let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
        return (http.statusCode, rows)
    }
    private static func strField(_ v: String) -> [String: Any] { ["stringValue": v] }
    private static func getString(_ doc: [String: Any], _ field: String) -> String {
        ((doc["fields"] as? [String: Any])?[field] as? [String: Any])?["stringValue"] as? String ?? ""
    }
    private static func getDays(_ doc: [String: Any]) -> [String] {
        let fields = doc["fields"] as? [String: Any]
        let days = fields?["days"] as? [String: Any]
        let arr = days?["arrayValue"] as? [String: Any]
        let vals = arr?["values"] as? [[String: Any]] ?? []
        var out: [String] = []
        for v in vals {
            if let d = v["stringValue"] as? String, !d.isEmpty, !out.contains(d) { out.append(d) }
        }
        return out
    }
    private static func nowISO() -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: Date())
    }
    private static func redemptionBody(code: String, device: String, days: [String]) -> [String: Any] {
        ["fields": [
            "code": strField(code),
            "device": strField(device),
            "days": ["arrayValue": ["values": days.map { strField($0) }]],
            "updated": strField(nowISO()),
        ]]
    }

    // MARK: 註冊自己個碼（撞碼換碼，最多 3 次）
    @discardableResult
    static func registerOwnCode(store: Store) async -> Bool {
        let me = deviceHash(store: store)
        for _ in 0..<3 {
            let code = ownCode(store: store)
            let (status, doc) = await fsRequest("GET", "/codes/\(code)")
            if status == 200 {
                let owner = getString(doc, "owner")
                // 找回嘅碼 owner 係舊電話，唔係撞碼，唔可以換走佢
                if owner == me || store.data.settings.referralCodeRecovered {
                    store.data.settings.referralCodeRegistered = true
                    return true
                }
                store.data.settings.referralCode = ""
                store.data.settings.referralCodeRegistered = false
                store.data.settings.referralCodeRecovered = false
                _ = ownCode(store: store)   // 換新碼再試
                continue
            }
            if status == 404 {
                let body: [String: Any] = ["fields": [
                    "owner": strField(me), "created": strField(nowISO())]]
                let (cs, _) = await fsRequest("POST", "/codes?documentId=\(code)", body: body)
                if cs == 200 {
                    store.data.settings.referralCodeRegistered = true
                    return true
                }
                if cs == 409 { continue }   // 同時撞碼，重試
                return false
            }
            return false   // 離線/其他錯誤，下次開App再試
        }
        return false
    }

    // MARK: 查進度（days>=3 數量）；失敗回 -1，顯示快取唔扮最新
    @discardableResult
    static func fetchProgress(store: Store) async -> Int {
        // v300 測試模式唔連後台,顯示本機數
        guard !Sim300.isActive else { return store.data.settings.referralQualified }
        let q: [String: Any] = ["structuredQuery": [
            "from": [["collectionId": "redemptions"]],
            "where": ["fieldFilter": [
                "field": ["fieldPath": "code"], "op": "EQUAL",
                "value": strField(ownCode(store: store))]],
        ]]
        let (status, rows) = await fsRunQuery(q)
        guard status == 200 else { return -1 }
        var count = 0
        for row in rows {
            if let doc = row["document"] as? [String: Any], getDays(doc).count >= 3 {
                count += 1
            }
        }
        store.data.settings.referralQualified = count
        return count
    }

    // MARK: 每日上報（唔同日子先加，夠 3 日唔使再上報；離線下次補）
    static func dailyReport(store: Store) async {
        let code = store.data.settings.referralEnteredCode
        guard !code.isEmpty else { return }
        let today = Date().key
        guard store.data.settings.referralLastReport != today else { return }
        let me = deviceHash(store: store)
        let docId = code + "_" + me
        let (status, doc) = await fsRequest("GET", "/redemptions/\(docId)")
        var days: [String] = []
        if status == 200 {
            days = getDays(doc)
        } else if status != 404 {
            return   // 離線，下次再試
        }
        if !days.contains(today) && days.count < 3 { days.append(today) }
        let body = redemptionBody(code: code, device: me, days: days)
        let (ws, _) = status == 404
            ? await fsRequest("POST", "/redemptions?documentId=\(docId)", body: body)
            : await fsRequest("PATCH", "/redemptions/\(docId)"
                + "?updateMask.fieldPaths=code&updateMask.fieldPaths=device"
                + "&updateMask.fieldPaths=days&updateMask.fieldPaths=updated", body: body)
        if ws == 200 {
            store.data.settings.referralLastReport = today
            store.data.settings.referralMyDays = days
        }
    }

    static func syncOnOpen(store: Store) async {
        guard !Sim300.isActive else { return } // v300 測試模式唔真寫後台
        await registerOwnCode(store: store)
        await dailyReport(store: store)
        await fetchProgress(store: store)
    }

    // MARK: 入朋友邀請碼（唔入自己、一部機只入一次、碼要存在）
    static func enterCode(store: Store, raw: String) async -> (ok: Bool, msg: String) {
        guard !Sim300.isActive else {
            return (false, "測試模式（模擬新用戶）期間唔入邀請碼，結束測試先用得返。")
        }
        guard let code = normalize(raw) else {
            return (false, "邀請碼格式唔啱，檢查下再入。")
        }
        if code == ownCode(store: store) {
            return (false, "呢個係你自己嘅邀請碼，唔可以入自己㗎 😂")
        }
        if !store.data.settings.referralEnteredCode.isEmpty {
            return (false, "你已入咗朋友嘅邀請碼：\(store.data.settings.referralEnteredCode)")
        }
        let me = deviceHash(store: store)
        let (status, doc) = await fsRequest("GET", "/codes/\(code)")
        if status == 404 { return (false, "搵唔到呢個邀請碼，檢查下有冇打錯。") }
        guard status == 200 else { return (false, "暫時連唔到後台，遲啲有網絡再入過。") }
        if getString(doc, "owner") == me {
            return (false, "呢個係你自己嘅邀請碼，唔可以入自己㗎 😂")
        }
        let docId = code + "_" + me
        let (exStatus, _) = await fsRequest("GET", "/redemptions/\(docId)")
        if exStatus == 200 {
            store.data.settings.referralEnteredCode = code
            return (true, "你之前已經入咗呢個碼，唔使再入。")
        }
        guard exStatus == 404 else { return (false, "暫時連唔到後台，遲啲有網絡再入過。") }
        let today = Date().key
        let (cs, _) = await fsRequest("POST", "/redemptions?documentId=\(docId)",
                                      body: redemptionBody(code: code, device: me, days: [today]))
        guard cs == 200 else { return (false, "暫時連唔到後台，遲啲有網絡再入過。") }
        store.data.settings.referralEnteredCode = code
        store.data.settings.referralLastReport = today
        store.data.settings.referralMyDays = [today]
        return (true, "入碼成功 ✅ 唔同日子用滿 3 日，就幫朋友計成功推薦 1 位。")
    }

    // MARK: 找回我嘅邀請碼（確認喺 UI 做完雙確認先叫呢度）
    static func recoverCode(store: Store, raw: String) async -> (ok: Bool, msg: String) {
        guard !Sim300.isActive else {
            return (false, "測試模式（模擬新用戶）期間唔找回邀請碼，結束測試先用得返。")
        }
        guard let code = normalize(raw) else {
            return (false, "邀請碼格式唔啱，檢查下再入。")
        }
        if code == ownCode(store: store) {
            return (false, "呢個已經係你而家嘅邀請碼，唔使找回。")
        }
        if code == store.data.settings.referralEnteredCode {
            return (false, "呢個係你入咗嘅朋友邀請碼，唔可以當自己個碼找回。")
        }
        let (status, _) = await fsRequest("GET", "/codes/\(code)")
        if status == 404 { return (false, "搵唔到呢個邀請碼，檢查下有冇打錯。") }
        guard status == 200 else { return (false, "暫時連唔到後台，遲啲有網絡再入過。") }
        store.data.settings.referralCode = code
        store.data.settings.referralCodeRegistered = true
        store.data.settings.referralCodeRecovered = true
        store.data.settings.referralQualified = 0
        let count = await fetchProgress(store: store)
        if count >= 10 { return (true, "🎉 已集齊 10 位，永久免廣告已解鎖！") }
        return (true, "找回成功 ✅ 邀請碼同推薦進度已經跟返你。")
    }
}

/// 🎁 推薦頁（跟 Android 截圖版面同原文）
struct ReferralView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var status = "正在連接後台更新進度…"
    @State private var friendInput = ""
    @State private var recoverInput = ""
    @State private var busy = false
    @State private var showHalfInfo = false
    @State private var recoverStep = 0   // 0 無, 1 第一確認, 2 第二確認
    @State private var copied = false

    private var code: String { store.data.settings.referralCode }
    private var progress: Int { store.data.settings.referralQualified }

    var body: some View {
        ZStack {
            PageBackgroundView(page: .settings)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("🎁 推薦").font(.title2).bold()
                    Text("🎁 推薦朋友用 DaYDaY，免費解鎖免廣告！\n\n點玩：將你嘅邀請碼俾朋友，朋友入碼之後，喺唔同日子用 App 滿 3 日，先計成功推薦 1 位。集齊 5 位，刪廣告半價 HK$39（原價 HK$78）；集齊 10 位，即刻免費解鎖永久免廣告。")
                    Text("你嘅邀請碼").bold()
                    Text(code.isEmpty ? "…" : code)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(hex: "#E8EEF7"))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    ShareLink(item: "我用緊 DaYDaY 排班月曆，排班、備忘、日記、記數一 App 搞掂！下載之後入我嘅邀請碼 \(code)，用滿 3 日幫我集齊 10 位朋友免費免廣告 🙏") {
                        Text("📤 分享邀請碼").bold().foregroundColor(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(Color(hex: "#1D7FD1"))
                            .clipShape(Capsule())
                    }
                    Button {
                        UIPasteboard.general.string = code
                        copied = true
                        status = "邀請碼已複製 ✅"
                    } label: {
                        Text("📋 複製邀請碼").bold().foregroundColor(Color(hex: "#1D7FD1"))
                            .frame(maxWidth: .infinity).padding(.vertical, 14)
                            .background(Color(hex: "#E8EEF7"))
                            .clipShape(Capsule())
                    }
                    Text("推薦進度").bold().padding(.top, 4)
                    ProgressView(value: Double(min(10, progress)), total: 10)
                    Text("已成功推薦：\(progress) / 10 位").bold()
                    Text(status).font(.caption).foregroundColor(Color.black.opacity(0.6))
                    halfButton
                    enterSection
                    recoverSection
                    HStack {
                        Spacer()
                        Button("返回設定") { dismiss() }
                            .foregroundColor(.black)
                        Button("完成") { dismiss() }
                            .bold().foregroundColor(.white)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(Color.red).clipShape(Capsule())
                    }
                    .padding(.top, 8)
                }
                .padding(18)
                // v1-290 卡片寫死白底(0.92),字色跟卡片底色走:
                // 黑字。以前冇定字色,繼承設定頁白字,白底白字
                // 成版白雪雪睇唔到。按鈕藍底/紅底白字照舊。
                .foregroundColor(.black)
                .background(Color.white.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .padding(12)
            }
        }
        .navigationTitle("🎁 推薦")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .alert("🎉 已集齊 5 位：刪廣告半價 HK$39", isPresented: $showHalfInfo) {
            Button("知道") {}
        } message: {
            Text("你已集齊 5 位成功推薦，可以用半價 HK$39（原價 HK$78）永久刪除廣告。付費功能即將推出，到時經應用商店安全付款，半價資格會跟你嘅推薦進度保留。集齊 10 位就免費，唔使再俾錢。")
        }
        .alert("確認找回邀請碼？", isPresented: Binding(
            get: { recoverStep == 1 }, set: { if !$0 && recoverStep == 1 { recoverStep = 0 } })) {
            Button("取消", role: .cancel) { recoverStep = 0 }
            Button("確認") { recoverStep = 2 }
        } message: {
            Text("你而家嘅邀請碼 \(code) 會俾 \(ReferralService.normalize(recoverInput) ?? recoverInput) 取代，推薦進度改跟 \(ReferralService.normalize(recoverInput) ?? recoverInput) 計。任何人知道你個碼都可以找回你嘅進度，確定呢個係你自己嘅舊碼先好繼續。")
        }
        .alert("⚠️ 再確認一次", isPresented: Binding(
            get: { recoverStep == 2 }, set: { if !$0 && recoverStep == 2 { recoverStep = 0 } })) {
            Button("取消", role: .cancel) { recoverStep = 0 }
            Button("確認找回", role: .destructive) {
                recoverStep = 0
                Task { await doRecover() }
            }
        } message: {
            Text("⚠️ 找回會取代而家呢部機嘅邀請碼，舊進度跟返入嗰個碼計。任何人知道你個碼都可以喺佢部機找回你嘅進度，所以唔好隨便俾陌生人知你個碼。")
        }
    }

    private var halfButton: some View {
        Group {
            if progress >= 10 {
                pill("🎉 已集齊 10 位：免費免廣告", enabled: false) {}
            } else if progress >= 5 {
                pill("🎉 已集齊 5 位：刪廣告半價 HK$39", enabled: true) { showHalfInfo = true }
            } else {
                pill("集齊 5 位可享刪廣告半價 HK$39（而家 \(progress) / 5）", enabled: false) {}
            }
        }
    }
    private func pill(_ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).bold()
                .foregroundColor(enabled ? .white : Color.black.opacity(0.55))
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(enabled ? Color(hex: "#1D7FD1") : Color(hex: "#E8EEF7"))
                .clipShape(Capsule())
        }
        .disabled(!enabled)
    }

    @ViewBuilder private var enterSection: some View {
        Text("入朋友嘅邀請碼").bold().padding(.top, 4)
        let entered = store.data.settings.referralEnteredCode
        if !entered.isEmpty {
            let days = max(1, store.data.settings.referralMyDays.count)
            Text("你已入咗朋友嘅邀請碼：\(entered)\n已用日數：\(min(3, days)) / 3 日（唔同日子開 App 自動上報）")
        } else {
            Text("朋友俾咗邀請碼你？喺度入，之後唔同日子用滿 3 日，就幫朋友計成功推薦 1 位。一部機只可以入一次碼。")
                .font(.subheadline).foregroundColor(Color.black.opacity(0.6))
            TextField("例如：DAYDAY-ABC123", text: $friendInput)
                .foregroundColor(.black)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.4)))
            Button(busy ? "正在驗證邀請碼…" : "入碼") {
                Task { await doEnter() }
            }
            .bold().foregroundColor(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Color(hex: "#1D7FD1")).clipShape(Capsule())
            .disabled(busy)
        }
    }

    private var recoverSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("找回我嘅邀請碼").bold().padding(.top, 4)
            Text("換咗新電話、冇備份還原？入返你舊電話嘅邀請碼，就可以找回之前嘅推薦進度，夠 10 位即刻解鎖免廣告。")
                .font(.subheadline).foregroundColor(Color.black.opacity(0.6))
            TextField("例如：DAYDAY-ABC123", text: $recoverInput)
                .foregroundColor(.black)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(12)
                .background(Color.white)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.gray.opacity(0.4)))
            Button(busy ? "正在找回邀請碼…" : "找回邀請碼") {
                // 先做本機檢查，唔啱即講，唔使彈確認
                guard let c = ReferralService.normalize(recoverInput) else {
                    status = "邀請碼格式唔啱，檢查下再入。"; return
                }
                if c == code { status = "呢個已經係你而家嘅邀請碼，唔使找回。"; return }
                if c == store.data.settings.referralEnteredCode {
                    status = "呢個係你入咗嘅朋友邀請碼，唔可以當自己個碼找回。"; return
                }
                recoverStep = 1
            }
            .bold().foregroundColor(.white)
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .background(Color(hex: "#1D7FD1")).clipShape(Capsule())
            .disabled(busy)
            Text("⚠️ 找回會取代而家呢部機嘅邀請碼，舊進度跟返入嗰個碼計。任何人知道你個碼都可以喺佢部機找回你嘅進度，所以唔好隨便俾陌生人知你個碼。")
                .font(.caption).foregroundColor(Color.black.opacity(0.6))
        }
    }

    private func refresh() async {
        _ = ReferralService.ownCode(store: store)
        let registered = await ReferralService.registerOwnCode(store: store)
        let count = await ReferralService.fetchProgress(store: store)
        if count >= 0 {
            status = count >= 10
                ? "🎉 已集齊 10 位，永久免廣告已解鎖！"
                : count >= 5
                ? "🎉 已集齊 5 位，刪廣告半價 HK$39 資格已解鎖！集齊 10 位免費。"
                : "進度已更新。朋友入碼後用滿 3 日會自動計入。"
        } else {
            status = registered
                ? "暫時連唔到後台，顯示上次進度，遲啲開返再更新。"
                : "暫時連唔到後台，邀請碼照樣可以分享，有網絡嗰陣會自動註冊同更新進度。"
        }
    }
    private func doEnter() async {
        busy = true
        status = "正在驗證邀請碼…"
        let r = await ReferralService.enterCode(store: store, raw: friendInput)
        status = r.msg
        busy = false
    }
    private func doRecover() async {
        busy = true
        status = "正在找回邀請碼…"
        let r = await ReferralService.recoverCode(store: store, raw: recoverInput)
        status = r.msg
        busy = false
        if r.ok { await refresh() }
    }
}
