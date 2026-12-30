
import SwiftUI
import UIKit
import CryptoKit

// v310 公會聯網:跟Android同一Firebase dayday-1c51e,Firestore REST唔加SDK。
// collections guilds260/guild_members260/guild_chat263,欄位同Android完全一致:
// guilds260: name/leader/level/exp/coins/mats/bossHp/bossMax/bossRound/updated
// guild_members260 doc id={guildId}_{memberId}: guildId/memberId/name/contrib/damage/updated
// guild_chat263: guildId/memberId/name/text/updated(內部廣播都係呢個shape)
// 唔加新欄位,讀到嘅未知欄位原樣保存PATCH返,唔整爛Android讀取。
enum GuildVal310: Equatable {
    case s(String), i(Int64), b(Bool)
    var str: String { if case .s(let v) = self { return v }; return "" }
    var int: Int64 {
        switch self {
        case .i(let v): return v
        case .s(let v): return Int64(v) ?? 0
        case .b(let v): return v ? 1 : 0
        }
    }
}
struct GuildDoc310: Identifiable, Equatable {
    var id: String
    var f: [String: GuildVal310] = [:]
    func s(_ k: String) -> String { f[k]?.str ?? "" }
    func i(_ k: String) -> Int64 { f[k]?.int ?? 0 }
}
@MainActor
enum GuildService310 {
    private static let fsBase =
        "https://firestore.googleapis.com/v1/projects/dayday-1c51e"
        + "/databases/(default)/documents"
    private static let fsKey = "AIzaSyBluP6pa3rB6iiEV3aD3T0SVkK2KZQWJ9w"
    // Android:SHA-256("dayday-guild260:"+ANDROID_ID)頭8byte hex。
    // iOS用identifierForVendor,同一部機穩定;同Android機係唔同memberId(唔同裝置)。
    static func memberId() -> String {
        let raw = UIDevice.current.identifierForVendor?.uuidString
            ?? "local-device"
        let h = SHA256.hash(data: Data(("dayday-guild260:" + raw).utf8))
        return h.prefix(8).map { String(format: "%02x", $0) }.joined()
    }
    static func cleanName(_ n: String) -> String {
        var out = ""
        for ch in n.unicodeScalars {
            if ch.value == 0xFFFD || ch.value < 0x20 || ch.value == 0x7F {
                continue
            }
            out.unicodeScalars.append(ch)
            if out.count >= 12 { break }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
    private static func request(_ method: String, _ path: String,
                                body: [String: Any]? = nil)
        async -> (Int, [String: Any]) {
        let sep = path.contains("?") ? "&" : "?"
        guard let url = URL(string: fsBase + path + sep + "key=" + fsKey)
        else { return (-1, [:]) }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            req.setValue("application/json",
                         forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONSerialization.data(
                withJSONObject: body)
        }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse else { return (-1, [:]) }
        let obj = (try? JSONSerialization.jsonObject(with: data))
            as? [String: Any] ?? [:]
        return (http.statusCode, obj)
    }
    private static func parseDoc(_ doc: [String: Any]) -> GuildDoc310 {
        let name = doc["name"] as? String ?? ""
        var out = GuildDoc310(
            id: name.split(separator: "/").last.map(String.init) ?? "")
        if let fields = doc["fields"] as? [String: Any] {
            for (k, v) in fields {
                guard let fv = v as? [String: Any] else { continue }
                if let iv = fv["integerValue"] as? String {
                    out.f[k] = .i(Int64(iv) ?? 0)
                } else if let bv = fv["booleanValue"] as? Bool {
                    out.f[k] = .b(bv)
                } else if let sv = fv["stringValue"] as? String {
                    out.f[k] = .s(sv)
                }
            }
        }
        return out
    }
    private static func fieldsBody(_ f: [String: GuildVal310])
        -> [String: Any] {
        var fields: [String: Any] = [:]
        for (k, v) in f {
            switch v {
            case .s(let s): fields[k] = ["stringValue": s]
            case .i(let i): fields[k] = ["integerValue": String(i)]
            case .b(let b): fields[k] = ["booleanValue": b]
            }
        }
        return ["fields": fields]
    }
    static func loadAll() async
        -> (ok: Bool, err: String, guilds: [GuildDoc310],
            members: [GuildDoc310], chat: [GuildDoc310]) {
        let (st, obj) = await request("GET", "/guilds260?pageSize=50")
        guard st == 200 else {
            return (false, st == 403
                    ? "Firestore Rules未開guilds260（HTTP 403）"
                    : st == -1 ? "冇網絡/連唔到Firebase"
                    : "Firebase回覆HTTP \(st)", [], [], [])
        }
        let guilds = (obj["documents"] as? [[String: Any]] ?? [])
            .map(parseDoc)
        let (st2, obj2) = await request(
            "GET", "/guild_members260?pageSize=300")
        let members = st2 == 200
            ? (obj2["documents"] as? [[String: Any]] ?? []).map(parseDoc)
            : []
        let (st3, obj3) = await request(
            "GET", "/guild_chat263?pageSize=300&orderBy=updated%20desc")
        let chat = st3 == 200
            ? (obj3["documents"] as? [[String: Any]] ?? []).map(parseDoc)
            : []
        return (true, "", guilds, members, chat)
    }
    // PATCH公會+自己成員行(Android guildPersist260同一做法),成功先回true
    static func persist(guild: GuildDoc310, me: GuildDoc310?) async -> Bool {
        var gf = guild.f
        gf["updated"] = .i(Int64(Date().timeIntervalSince1970 * 1000))
        let (st, _) = await request("PATCH", "/guilds260/" + guild.id,
                                    body: fieldsBody(gf))
        guard st == 200 else { return false }
        if let me {
            var mf = me.f
            mf["updated"] = .i(Int64(Date().timeIntervalSince1970 * 1000))
            let (st2, _) = await request(
                "PATCH",
                "/guild_members260/" + guild.id + "_" + memberId(),
                body: fieldsBody(mf))
            return st2 == 200
        }
        return true
    }
    static func postChat(guildId: String, name: String,
                         text: String) async -> Bool {
        let f: [String: GuildVal310] = [
            "guildId": .s(guildId), "memberId": .s(memberId()),
            "name": .s(name), "text": .s(text),
            "updated": .i(Int64(Date().timeIntervalSince1970 * 1000))]
        let (st, _) = await request("POST", "/guild_chat263",
                                    body: fieldsBody(f))
        return st == 200
    }
    // 聊天顯示過濾跟Android guildChatDisplay293:
    // nil=隱藏,"S:"開頭=系統通知,其餘原文
    static func chatDisplay(_ m: GuildDoc310, myName: String) -> String? {
        let t = m.s("text")
        let nm = m.s("memberId") == memberId()
            ? myName : cleanName(m.s("name"))
        if t.hasPrefix("[職位289] ") {
            let pp = t.split(separator: " ", maxSplits: 3).map(String.init)
            if pp.count >= 4 { return "S:" + pp[3] + " 被任命為" + pp[2] }
            return nil
        }
        if t.hasPrefix("[開Boss291]") { return nil }
        if t.hasPrefix("[擊殺] ") {
            return "S:公會Boss " + String(t.dropFirst(5))
        }
        if t.hasPrefix("[組隊290]") { return "S:" + nm + " 開咗冒險團預約隊" }
        if t.hasPrefix("[加入290]") { return "S:" + nm + " 加入咗冒險團預約隊" }
        if t.hasPrefix("[取消290]") { return "S:" + nm + " 取消咗冒險團預約" }
        if t.hasPrefix("[出發290]") { return "S:冒險團夠人出發咗" }
        if t.hasPrefix("[冒險加速292]") { return nil }
        if t.range(of: #"^\[[^\]]*\d{3}\]"#,
                   options: .regularExpression) != nil { return nil }
        if t.hasPrefix("[旗幟293]") || t.hasPrefix("[旗幟圖293]") {
            return nil
        }
        return t
    }
    // 旗幟:掃聊天最新[旗幟293] emoji;[旗幟圖293] base64圖iOS顯示🚩代替(未搬圖像解碼顯示)
    static func flags(chat: [GuildDoc310]) -> [String: String] {
        var out: [String: String] = [:]
        for m in chat {
            let gid = m.s("guildId")
            if gid.isEmpty || out[gid] != nil { continue }
            let t = m.s("text")
            if t.hasPrefix("[旗幟293] ") {
                out[gid] = String(t.dropFirst(8))
            } else if t.hasPrefix("[旗幟圖293]") {
                out[gid] = "🚩"
            }
        }
        return out
    }
    static func role(chat: [GuildDoc310], guild: GuildDoc310?,
                     memberId mid: String) -> String {
        if let g = guild, g.s("leader") == mid { return "會長" }
        var role = "會員"
        // chat新到舊,舊到新掃先拎到最新任命
        for m in chat.reversed() {
            let t = m.s("text")
            if t.hasPrefix("[職位289] ") {
                let pp = t.split(separator: " ").map(String.init)
                if pp.count >= 3 && pp[1] == mid { role = pp[2] }
            }
        }
        return role
    }
}
