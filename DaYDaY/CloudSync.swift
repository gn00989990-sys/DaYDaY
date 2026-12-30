import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

// MARK: - Cloud sync: Google Drive (appDataFolder) + Dropbox (App folder)
//
// Synced with Android v1-126. Same public client IDs as Android (public
// IDs only — there are NO client secrets in this file, and none are
// needed: both flows use OAuth 2.0 authorization code + PKCE).
//   Google iOS client ID (project dayday-517904; bundle com.siusang.dayday
//   must be registered on that iOS client in Google Cloud console):
//     580404959743-2llfi2kttt96l0amndei5s54m8frn049.apps.googleusercontent.com
//   Dropbox App key (app "DaYDaY Shift Calendar", App folder access,
//   scopes files.content.write/read + files.metadata.read; redirect URI
//   dayday://oauth/dropbox must stay registered in the Dropbox console):
//     cbsbo3h3ycap2dp
// Redirect schemes are declared in Info.plist (dayday +
// com.googleusercontent.apps.580404959743-2llfi2kttt96l0amndei5s54m8frn049).
// Payload is the same JSON as backup export, file name "dayday-backup.json"
// in the Drive appDataFolder / Dropbox app folder, so Android ⇄ iOS
// backups are interchangeable.
//
// Tokens live in the Keychain (this-device-only, after-first-unlock),
// never in UserDefaults. Access tokens are refreshed automatically;
// a failed refresh throws .needsReconnect so the UI can ask the user to
// connect again. OneDrive was dropped on Android — do not re-add.
//
// ⚠️ Written on Linux, NOT compiled with Xcode and NOT tested against
// live Google/Dropbox accounts. First TestFlight build must verify:
// connect → upload → delete app data → download → restore, for both
// providers, before telling users cloud sync works. Settings UI is wired
// to the APIs below but remains device-untested.
enum CloudConfig {
    static let googleClientID = "580404959743-2llfi2kttt96l0amndei5s54m8frn049.apps.googleusercontent.com"
    static let dropboxAppKey = "cbsbo3h3ycap2dp"
    static let backupFileName = "dayday-backup.json"
    /// v1-276 Android上載埋呢份(backup.json內容),iPhone拉呢份轉換;
    /// 以前淨搵dayday-backup.json,Android雲端得zip,永遠搵唔到。
    static let androidBackupFileName = "dayday-ios-backup.json"
    /// Reversed-client-ID scheme Google expects for iOS clients.
    static var googleRedirectScheme: String {
        "com.googleusercontent.apps." +
            googleClientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
    }
    static var googleRedirectURI: String { "\(googleRedirectScheme):/oauth2redirect" }
    static let dropboxRedirectURI = "dayday://oauth/dropbox"
}

enum CloudProvider: String, CaseIterable {
    case googleDrive
    case dropbox
    var displayName: String { self == .googleDrive ? "Google Drive" : "Dropbox" }
    /// v1-289 Google/Dropbox Keychain account一早已分開
    /// (googleDrive / dropbox),唔共用、唔會互相覆蓋或刪除;
    /// 值故意唔改,改咗舊token即刻變-25300搵唔到。
    var keychainAccount289: String { rawValue }
}

enum CloudSyncError: LocalizedError {
    case cancelled
    case notConnected(CloudProvider)
    case needsReconnect(CloudProvider)
    case backupNotFound(CloudProvider)
    case http(Int, String)
    case invalidResponse(String)

    var errorDescription: String? {
        switch self {
        case .cancelled: return "已取消連接。"
        case .notConnected(let p): return "未連接 \(p.displayName)，請先連接。"
        case .needsReconnect(let p): return "\(p.displayName) 登入已過期，請重新連接。"
        case .backupNotFound(let p): return "\(p.displayName) 入面搵唔到備份檔。"
        case .http(let code, let body): return "雲端伺服器回覆 \(code)：\(body.prefix(200))"
        case .invalidResponse(let what): return "雲端回覆唔啱格式（\(what)）。"
        }
    }
}

@MainActor
final class CloudSync {
    static let shared = CloudSync()
    private init() {}

    private var authSession: ASWebAuthenticationSession?
    // v1-288 Keychain存唔入嗰陣嘅記憶體暫存:登入成功即刻有得用,
    // 唔好一撳下載又彈登入loop;狀態行會明講係暫存,重開App
    // 如果Keychain真係冇存到就要再登入,唔扮永久連接。
    private var memoryToken288: [String: Token] = [:]
    private let presentationProvider = CloudPresentationProvider()

    // MARK: Public API (all async throws; call from Settings UI)

    func isConnected(_ provider: CloudProvider) -> Bool {
        // v1-286 以前淨睇Keychain有冇data:解唔到都話已連接,
        // 一下載validAccessToken解唔到就報未連接,前後矛盾。
        load(provider) != nil
    }
    /// v1-286 最近一次雲端錯誤(俾設定頁顯示,查證據唔靠估;唔含token)
    func lastError286(_ provider: CloudProvider) -> String {
        UserDefaults.standard.string(
            forKey: "dayday.cloud.lastError286.\(provider.rawValue)") ?? ""
    }
    private func noteError286(_ provider: CloudProvider, _ msg: String) {
        UserDefaults.standard.set(String(msg.prefix(160)),
            forKey: "dayday.cloud.lastError286.\(provider.rawValue)")
        UserDefaults.standard.synchronize() // v1-290 即刻落碟,閃退都查得返
    }
    // v1-287 即時狀態(設定頁雲端同步下面顯示,影相查邊步斷;
    // 只寫步驟/HTTP碼/錯誤碼,唔寫token內容)
    func status287(_ provider: CloudProvider) -> String {
        UserDefaults.standard.string(
            forKey: "dayday.cloud.status287.\(provider.rawValue)") ?? "未有記錄"
    }
    func noteStatus287(_ provider: CloudProvider, _ msg: String) {
        let t = DateFormatter()
        t.dateFormat = "HH:mm:ss"
        UserDefaults.standard.set("\(t.string(from: Date())) \(msg)",
            forKey: "dayday.cloud.status287.\(provider.rawValue)")
        UserDefaults.standard.synchronize() // v1-290 同上
    }
    // v1-289 上次存入診斷獨立保存(只存錯誤碼/refresh有無,唔存token):
    // 以前狀態得一格,存入失敗碼俾之後「讀取碼-25300」覆蓋晒,
    // 影相查唔返存入嗰步出咩事。-25300=errSecItemNotFound,
    // 即係嗰件item根本唔存在,唔係解唔到、唔係鎖機讀唔到
    // (鎖機未首次解鎖係-25308)。下次失敗狀態會帶埋上次存入碼:
    // 存入碼0驗證成功但之後-25300=存完之後item消失/存取組變咗;
    // 存入碼非0=存嗰陣已失敗;未存過=登入未行到存入嗰步。
    private func saveDiag289(_ provider: CloudProvider) -> String {
        UserDefaults.standard.string(
            forKey: "dayday.cloud.saveDiag289.\(provider.rawValue)") ?? "未存過"
    }
    private func noteSaveDiag289(_ provider: CloudProvider, _ msg: String) {
        UserDefaults.standard.set(String(msg.prefix(160)),
            forKey: "dayday.cloud.saveDiag289.\(provider.rawValue)")
        UserDefaults.standard.synchronize() // v1-290 同上
    }
    /// 狀態行用:讀取碼行先(影相截圖都睇到),跟住記憶體同上次存入。
    private func diag289(_ provider: CloudProvider) -> String {
        let readCode = Keychain.loadStatus(
            account: provider.keychainAccount289).1
        let mem = memoryToken288[provider.rawValue] == nil ? "無" : "有"
        let file290 = TokenFile290.load(provider.rawValue) == nil ? "無" : "有"
        return "讀取碼\(readCode) 記憶體=\(mem) 檔案=\(file290) 上次存入:\(saveDiag289(provider))"
    }
    // v1-287 還原守衛:還原前將token留喺記憶體,還原後驗證
    // Keychain仲有冇token;冇咗就寫返入去,唔俾還原食走連接。
    // (查過importData本身冇掂Keychain,呢個係保險,唔係證實根源)
    private var restoreGuard287: [String: Token] = [:]
    func beginRestoreGuard287(_ provider: CloudProvider) {
        if let token = load(provider) {
            restoreGuard287[provider.rawValue] = token
            noteStatus287(provider, "還原前:token存在 refresh=\(token.refreshToken == nil ? "無" : "有") \(diag289(provider))")
        } else {
            noteStatus287(provider, "還原前:冇token refresh=無 \(diag289(provider))")
        }
    }
    func endRestoreGuard287(_ provider: CloudProvider) -> Bool {
        defer { restoreGuard287[provider.rawValue] = nil }
        // Keychain真係仲有可解token先講「保留」;得記憶體要明講暫存。
        if let raw = Keychain.load(account: provider.keychainAccount289),
           (try? JSONDecoder().decode(Token.self, from: raw)) != nil {
            noteStatus287(provider, "還原後:Keychain token保留 \(diag289(provider))")
            return true
        }
        if let token = restoreGuard287[provider.rawValue] {
            if save(token, for: provider) {
                noteStatus287(provider, "還原後:token曾消失,已寫返並驗證成功 \(saveDiag289(provider))")
                return true
            }
            // save失敗都已放記憶體:今次照用到,唔扮永久保留。
            noteStatus287(provider, "還原後:Keychain寫唔返,暫存記憶體,重開App要再登入 \(saveDiag289(provider))")
            return load(provider) != nil
        }
        if load(provider) != nil {
            noteStatus287(provider, "還原後:得記憶體暫存,重開App要再登入 \(diag289(provider))")
            return true
        }
        noteStatus287(provider, "還原後:冇token,變未連接 \(diag289(provider))")
        return false
    }

    /// Interactive OAuth connect (system browser sheet + PKCE).
    func connect(_ provider: CloudProvider) async throws {
        // v300 測試模式封鎖雲端連接/上載/下載/中斷,唔郁真備份同token
        guard !Sim300.isActive else {
            throw CloudSyncError.invalidResponse("測試模式（模擬新用戶）期間雲端停用，結束測試先用得返")
        }
        // v1-289 每步寫狀態:以前登入/換token失敗唔寫狀態,
        // 舊「讀取碼-25300」留喺度,分唔到係未存過定存唔入。
        noteStatus287(provider, "連接開始 \(diag289(provider))")
        let verifier = Self.makeCodeVerifier()
        let state = Self.randomString(length: 24)
        let url = try authorizeURL(provider: provider, verifier: verifier, state: state)
        let scheme = provider == .googleDrive
            ? CloudConfig.googleRedirectScheme : "dayday"
        let callback: URL
        do {
            callback = try await authenticate(url: url, callbackScheme: scheme)
        } catch {
            // v1-290 以前呢步失敗唔寫狀態,畫面永遠停喺「連接開始」,
            // 分唔到取消/瀏覽器錯誤/回調冇返。依家寫明邊步斷。
            noteStatus287(provider, "登入未完成(未換token未存):\(error.localizedDescription) \(diag289(provider))")
            noteError286(provider, "auth session: \(error.localizedDescription)")
            throw error
        }
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value
        }
        guard value("state") == state else {
            noteStatus287(provider, "登入回來但state唔啱,未存 \(diag289(provider))")
            throw CloudSyncError.invalidResponse("state mismatch")
        }
        guard let code = value("code") else {
            noteStatus287(provider, "登入回來但冇code(\(value("error") ?? "no code")),未存 \(diag289(provider))")
            throw CloudSyncError.invalidResponse(value("error") ?? "no code")
        }
        noteStatus287(provider, "登入回來,換token中")
        var token: Token
        do {
            token = try await exchangeCode(provider: provider, code: code,
                                           verifier: verifier)
        } catch {
            // 未行到存入嗰步就失敗:明講,唔好俾舊-25300誤導。
            noteStatus287(provider, "換token失敗,未存Keychain:\(error.localizedDescription) \(diag289(provider))")
            noteError286(provider, "token exchange: \(error.localizedDescription)")
            throw error
        }
        // v1-286 Google唔係次次回refresh_token:以前直接覆寫,
        // 舊refresh token俾食走,1小時後又要重新登入,次次都係。
        if token.refreshToken == nil {
            token.refreshToken = load(provider)?.refreshToken
        }
        noteStatus287(provider, "換token成功 refresh=\(token.refreshToken == nil ? "無" : "有"),存Keychain中")
        // v1-289 存完讀返驗證成功先報連接成功。驗證失敗唔扮成功:
        // 拋錯俾設定頁顯示存入碼/讀取碼,但token已喺記憶體暫存,
        // isConnected照計已連接,用戶即刻撳下載還原就用到,
        // 唔使再彈登入loop;重開App先要再登入,狀態行明講。
        guard save(token, for: provider) else {
            noteError286(provider, "keychain save failed, memory only: \(saveDiag289(provider))")
            throw CloudSyncError.invalidResponse(
                "已登入但Keychain同檔案都存唔入(\(saveDiag289(provider)))。今次唔使再登入,可即刻下載;重開App要再登入。")
        }
        noteStatus287(provider, "連接成功,存入讀返驗證成功 \(saveDiag289(provider))")
        noteError286(provider, "")
    }

    func disconnect(_ provider: CloudProvider) {
        guard !Sim300.isActive else { return } // v300 測試模式唔刪token
        memoryToken288[provider.rawValue] = nil
        restoreGuard287[provider.rawValue] = nil
        let delCode = Keychain.delete(account: provider.keychainAccount289)
        TokenFile290.delete(provider.rawValue) // v1-290 雙寫檔一齊刪
        noteSaveDiag289(provider, "中斷後未存過")
        noteStatus287(provider, "已中斷連接 刪除碼\(delCode)")
    }

    /// Upload backup JSON (Store.exportData()) overwriting the cloud copy.
    func uploadBackup(_ data: Data, to provider: CloudProvider) async throws {
        guard !Sim300.isActive else {
            throw CloudSyncError.invalidResponse("測試模式（模擬新用戶）期間唔上載，雲端備份冇郁")
        }
        guard data.count > 2 else {
            noteStatus287(provider, "上載拒絕:備份係空檔,唔覆蓋雲端,連接保留")
            throw CloudSyncError.invalidResponse("empty backup, upload refused")
        } // v1-277 空檔唔俾覆蓋雲端;v1-291 近空都拒絕
        // v1-286 唔再自動彈登入(v285嗰招實機次次斷):過期就明報,
        // 用戶撳重新連接,登入狀態保留唔刪token。
        // v1-291 上載以前冇401重試(下載有):access俾伺服器拒絕
        // 就即刻失敗,而家同下載一樣強制refresh一次再試;
        // 任何失敗都寫明步驟+錯誤碼,token保留唔登出。
        noteStatus287(provider, "上載開始 \(diag289(provider))")
        do {
            var access = try await validAccessToken(provider)
            noteStatus287(provider, "上載:access token可用,傳送備份檔")
            do {
                switch provider {
                case .googleDrive: try await driveUpload(data, accessToken: access)
                case .dropbox: try await dropboxUpload(data, accessToken: access)
                }
            } catch CloudSyncError.http(401, _) {
                noteStatus287(provider, "上載俾伺服器拒絕(401),強制refresh再試一次")
                access = try await forceRefresh286(provider)
                switch provider {
                case .googleDrive: try await driveUpload(data, accessToken: access)
                case .dropbox: try await dropboxUpload(data, accessToken: access)
                }
            }
        } catch {
            noteStatus287(provider, "上載失敗,連接保留唔登出:\(error.localizedDescription) \(diag289(provider))")
            noteError286(provider, "upload: \(error.localizedDescription)")
            throw error
        }
        noteStatus287(provider, "上載成功 \(diag289(provider))")
        noteError286(provider, "")
        UserDefaults.standard.set(Date().timeIntervalSince1970,
                                  forKey: "dayday.cloud.lastUpload.\(provider.rawValue)")
    }

    /// Download backup JSON; feed the result to Store.importData(_:).
    /// v1-276 兩份都試(Android檔+iOS檔),揀exportedAt較新嗰份;
    /// 兩份都冇先報搵唔到。
    func downloadBackup(from provider: CloudProvider) async throws -> Data {
        guard !Sim300.isActive else {
            throw CloudSyncError.invalidResponse("測試模式（模擬新用戶）期間唔下載還原，結束測試先用得返")
        }
        // v1-286 同上載:下載唔自動彈Google登入,refresh唔到就報
        // 登入已過期,token保留,用戶撳重新連接先登入。
        // v1-287 每步寫即時狀態,唔再靠估邊步斷。
        noteStatus287(provider, "下載開始:連接=\(isConnected(provider) ? "已連接" : "未連接") refresh=\(load(provider)?.refreshToken == nil ? "無" : "有") \(diag289(provider))")
        let access: String
        do {
            access = try await validAccessToken(provider)
        } catch {
            // v1-291 失敗寫明步驟,token保留唔登出,唔好淨係話未登入
            noteStatus287(provider, "下載失敗(拎access token嗰步),連接保留唔登出:\(error.localizedDescription) \(diag289(provider))")
            noteError286(provider, "download token: \(error.localizedDescription)")
            throw error
        }
        noteStatus287(provider, "下載:access token可用,搵備份檔")
        var found: [Data] = []
        var lastError291: Error? = nil // v1-291 逐份記低錯誤,唔好吞咗
        var access285 = access
        var retried285 = false
        for name in [CloudConfig.androidBackupFileName, CloudConfig.backupFileName] {
            do {
                switch provider {
                case .googleDrive:
                    found.append(try await driveDownload(accessToken: access285, name: name))
                case .dropbox:
                    found.append(try await dropboxDownload(accessToken: access285, name: name))
                }
            } catch CloudSyncError.http(401, _) where !retried285 {
                // v1-286 401先強制refresh一次再試,唔彈登入唔刪token;
                // refresh都唔得先報登入已過期。
                retried285 = true
                do {
                    access285 = try await forceRefresh286(provider)
                } catch {
                    lastError291 = error
                    noteStatus287(provider, "下載401後refresh失敗,連接保留唔登出:\(error.localizedDescription)")
                    continue
                }
                do {
                    switch provider {
                    case .googleDrive:
                        found.append(try await driveDownload(accessToken: access285, name: name))
                    case .dropbox:
                        found.append(try await dropboxDownload(accessToken: access285, name: name))
                    }
                } catch CloudSyncError.backupNotFound { continue }
                  catch { lastError291 = error; continue }
            } catch CloudSyncError.backupNotFound {
                continue
            } catch {
                // v1-291 以前第一份出錯靜靜吞咗試第二份,兩份都錯
                // 先報第二份,影相查唔到真因。依家逐份寫狀態記低。
                lastError291 = error
                noteStatus287(provider, "下載\(name)失敗,試另一份:\(error.localizedDescription)")
                continue
            }
        }
        guard !found.isEmpty else {
            if let lastError291 {
                noteStatus287(provider, "下載失敗,連接保留唔登出:\(lastError291.localizedDescription) \(diag289(provider))")
                noteError286(provider, "download: \(lastError291.localizedDescription)")
                throw lastError291
            }
            noteStatus287(provider, "下載失敗:搵唔到備份檔(404),連接保留")
            throw CloudSyncError.backupNotFound(provider)
        }
        noteStatus287(provider, "下載成功:\(found.count)份備份,揀最新還原")
        func exportedAt(_ d: Data) -> Double {
            guard let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
            else { return 0 }
            if let n = (o["exportedAt"] as? NSNumber)?.doubleValue { return n }
            if let n = (o["exportedAtMs"] as? NSNumber)?.doubleValue { return n }
            return 0
        }
        return found.max { exportedAt($0) < exportedAt($1) } ?? found[0]
    }

    func lastUploadDate(_ provider: CloudProvider) -> Date? {
        let t = UserDefaults.standard.double(
            forKey: "dayday.cloud.lastUpload.\(provider.rawValue)")
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    // MARK: OAuth plumbing

    private func authorizeURL(provider: CloudProvider, verifier: String,
                              state: String) throws -> URL {
        var c: URLComponents
        switch provider {
        case .googleDrive:
            c = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
            c.queryItems = [
                .init(name: "client_id", value: CloudConfig.googleClientID),
                .init(name: "redirect_uri", value: CloudConfig.googleRedirectURI),
                .init(name: "response_type", value: "code"),
                .init(name: "scope", value: "https://www.googleapis.com/auth/drive.appdata"),
                // v1-277 冇offline+consent Google唔俾refresh token,
                // access token 1小時過期後下載即彈未登入;補返先保持登入。
                .init(name: "access_type", value: "offline"),
                .init(name: "prompt", value: "consent"),
            ]
        case .dropbox:
            c = URLComponents(string: "https://www.dropbox.com/oauth2/authorize")!
            c.queryItems = [
                .init(name: "client_id", value: CloudConfig.dropboxAppKey),
                .init(name: "redirect_uri", value: CloudConfig.dropboxRedirectURI),
                .init(name: "response_type", value: "code"),
                .init(name: "token_access_type", value: "offline"),
                .init(name: "scope",
                      value: "files.content.write files.content.read files.metadata.read"),
            ]
        }
        c.queryItems! += [
            .init(name: "code_challenge", value: Self.codeChallenge(for: verifier)),
            .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: state),
        ]
        guard let url = c.url else {
            throw CloudSyncError.invalidResponse("authorize URL")
        }
        return url
    }

    private func authenticate(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url, callbackURLScheme: callbackScheme
            ) { [weak self] callbackURL, error in
                self?.authSession = nil
                if let callbackURL {
                    continuation.resume(returning: callbackURL)
                } else if let error = error as? ASWebAuthenticationSessionError,
                          error.code == .canceledLogin {
                    continuation.resume(throwing: CloudSyncError.cancelled)
                } else {
                    continuation.resume(throwing: error
                        ?? CloudSyncError.invalidResponse("no callback"))
                }
            }
            session.presentationContextProvider = presentationProvider
            session.prefersEphemeralWebBrowserSession = false
            authSession = session
            if !session.start() {
                authSession = nil
                continuation.resume(throwing:
                    CloudSyncError.invalidResponse("could not start auth session"))
            }
        }
    }

    private struct Token: Codable {
        var accessToken: String
        var refreshToken: String?
        var expiresAt: Date
    }

    private func tokenEndpoint(_ provider: CloudProvider) -> URL {
        provider == .googleDrive
            ? URL(string: "https://oauth2.googleapis.com/token")!
            : URL(string: "https://api.dropboxapi.com/oauth2/token")!
    }

    private func exchangeCode(provider: CloudProvider, code: String,
                              verifier: String) async throws -> Token {
        let clientID = provider == .googleDrive
            ? CloudConfig.googleClientID : CloudConfig.dropboxAppKey
        let redirect = provider == .googleDrive
            ? CloudConfig.googleRedirectURI : CloudConfig.dropboxRedirectURI
        return try await postToken(provider: provider, fields: [
            "grant_type": "authorization_code",
            "code": code,
            "client_id": clientID,
            "redirect_uri": redirect,
            "code_verifier": verifier,
        ], existingRefreshToken: nil)
    }

    private func postToken(provider: CloudProvider, fields: [String: String],
                           existingRefreshToken: String?) async throws -> Token {
        var req = URLRequest(url: tokenEndpoint(provider))
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded",
                     forHTTPHeaderField: "Content-Type")
        req.httpBody = fields
            .map { "\(Self.formEncode($0.key))=\(Self.formEncode($0.value))" }
            .joined(separator: "&").data(using: .utf8)
        let obj = try await jsonRequest(req)
        guard let access = obj["access_token"] as? String else {
            throw CloudSyncError.invalidResponse("access_token")
        }
        let lifetime = (obj["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        return Token(
            accessToken: access,
            refreshToken: (obj["refresh_token"] as? String) ?? existingRefreshToken,
            expiresAt: Date().addingTimeInterval(lifetime))
    }

    private func forceRefresh286(_ provider: CloudProvider) async throws -> String {
        guard let token = load(provider) else {
            noteStatus287(provider, "refresh唔到:冇token refresh=無 \(diag289(provider))")
            throw CloudSyncError.needsReconnect(provider)
        }
        guard let refresh = token.refreshToken else {
            noteStatus287(provider, "refresh唔到:refresh=無 \(diag289(provider))")
            throw CloudSyncError.needsReconnect(provider)
        }
        let clientID = provider == .googleDrive
            ? CloudConfig.googleClientID : CloudConfig.dropboxAppKey
        let renewed: Token
        do {
            renewed = try await postToken(provider: provider, fields: [
                "grant_type": "refresh_token",
                "refresh_token": refresh,
                "client_id": clientID,
            ], existingRefreshToken: refresh)
        } catch {
            // v1-289 refresh失敗唔刪token(以前都冇刪,明講俾狀態行):
            // 舊token留低,access未過期照用,過期先要重新連接。
            noteError286(provider, "refresh: \(error.localizedDescription)")
            noteStatus287(provider, "refresh失敗,token保留唔刪:\(error.localizedDescription) \(diag289(provider))")
            throw CloudSyncError.needsReconnect(provider)
        }
        // v1-289 以前save拋錯會俾上面catch當refresh失敗,
        // 明明refresh成功都報登入過期彈登入。依家存唔入Keychain
        // 都照用新access(記憶體暫存),狀態行寫存入碼/讀取碼。
        if save(renewed, for: provider) {
            noteError286(provider, "")
            noteStatus287(provider, "refresh成功,新access可用 \(saveDiag289(provider))")
        } else {
            noteError286(provider, "keychain save after refresh: \(saveDiag289(provider))")
            noteStatus287(provider, "refresh成功但Keychain存唔入,暫存記憶體照用 \(saveDiag289(provider))")
        }
        return renewed.accessToken
    }
    private func validAccessToken(_ provider: CloudProvider) async throws -> String {
        guard let token = load(provider) else {
            // v1-289 讀取碼+記憶體+上次存入一齊寫:分到係未存過、
            // 存唔入、定存完之後消失。呢度記憶體必然係無,
            // 有記憶體暫存load()唔會返nil,唔會行到呢度彈登入。
            let (raw289, readCode289) = Keychain.loadStatus(
                account: provider.keychainAccount289)
            if raw289 != nil {
                noteError286(provider, "token decode failed, load status \(readCode289); last save: \(saveDiag289(provider))")
                noteStatus287(provider, "失敗:Keychain有data但解唔到token 讀取碼\(readCode289) 記憶體=無 refresh=無 上次存入:\(saveDiag289(provider))")
                throw CloudSyncError.needsReconnect(provider)
            }
            noteStatus287(provider, "失敗:冇token 讀取碼\(readCode289) 記憶體=無 refresh=無 上次存入:\(saveDiag289(provider)),未連接")
            noteError286(provider, "keychain load status \(readCode289); last save: \(saveDiag289(provider))")
            throw CloudSyncError.notConnected(provider)
        }
        noteStatus287(provider, "token存在 refresh=\(token.refreshToken == nil ? "無" : "有") 過期剩\(Int(token.expiresAt.timeIntervalSinceNow / 60))分鐘 \(diag289(provider))")
        // v1-286 提早10分鐘refresh,唔等過期先發現refresh唔到
        if token.expiresAt.timeIntervalSinceNow > 600 {
            return token.accessToken
        }
        if token.refreshToken != nil {
            do { return try await forceRefresh286(provider) }
            catch {
                // refresh失敗唔刪token;access仲未過期就照用,唔即刻斷
                if token.expiresAt.timeIntervalSinceNow > 0 {
                    noteStatus287(provider, "refresh失敗,token保留唔刪,access未過期照用 \(diag289(provider))")
                    return token.accessToken
                }
                throw error
            }
        }
        if token.expiresAt.timeIntervalSinceNow > 0 {
            return token.accessToken
        }
        noteError286(provider, "no refresh token; last save: \(saveDiag289(provider))")
        noteStatus287(provider, "失敗:access過期 refresh=無 \(diag289(provider))")
        throw CloudSyncError.needsReconnect(provider)
    }

    /// v1-289 回傳Keychain係咪存入並讀返驗證成功;失敗唔拋錯,
    /// 由呼叫方決定點報(connect明報未永久連接、refresh照用)。
    /// 存入碼/讀取碼/refresh有無寫入saveDiag289獨立保存,
    /// 之後狀態覆蓋都查得返。token先放記憶體暫存,
    /// Keychain出事今次開App都用到,唔loop登入。
    @discardableResult
    private func save(_ token: Token, for provider: CloudProvider) -> Bool {
        memoryToken288[provider.rawValue] = token
        let refresh289 = token.refreshToken == nil ? "無" : "有"
        guard let data = try? JSONEncoder().encode(token) else {
            let diag = "存入碼encode失敗 讀取碼未讀 refresh=\(refresh289) 驗證失敗"
            noteSaveDiag289(provider, diag)
            noteStatus287(provider, "Keychain存入失敗:\(diag),暫存記憶體,重開App要再登入")
            return false
        }
        var (saveCode289, saveDetail289) = Keychain.save(
            data, account: provider.keychainAccount289)
        var (back289, readCode289) = Keychain.loadStatus(
            account: provider.keychainAccount289)
        var diag = "存入碼\(saveCode289)(\(saveDetail289)) 讀取碼\(readCode289) refresh=\(refresh289)"
        // 存完即刻讀返逐byte對:對唔上就刪走再add一次再驗,
        // 刪除碼/第二次存入碼/讀取碼全部記低,唔再得一個碼估。
        if saveCode289 != errSecSuccess || back289 != data {
            let delCode289 = Keychain.delete(
                account: provider.keychainAccount289)
            (saveCode289, saveDetail289) = Keychain.save(
                data, account: provider.keychainAccount289)
            (back289, readCode289) = Keychain.loadStatus(
                account: provider.keychainAccount289)
            diag += " 重試刪碼\(delCode289) 存入2碼\(saveCode289)(\(saveDetail289)) 讀取2碼\(readCode289)"
        }
        let keychainOK290 = saveCode289 == errSecSuccess && back289 == data
            && back289.flatMap {
                try? JSONDecoder().decode(Token.self, from: $0)
            } != nil
        // v1-290 雙寫:Keychain之外再寫一份去App沙盒檔案
        // (completeUntilFirstUserAuthentication保護),寫完讀返逐byte對。
        // 兩邊有一邊驗證成功就當存到,重開App讀得返,唔再靠一條路。
        let fileOK290 = TokenFile290.save(data, provider.rawValue)
        diag += " 檔案=\(fileOK290 ? "存入讀返成功" : "存入失敗")"
        let verified289 = keychainOK290 || fileOK290
        diag += verified289 ? " 驗證成功" : " 驗證失敗"
        noteSaveDiag289(provider, diag)
        if !verified289 {
            noteStatus287(provider, "Keychain同檔案都存入失敗:\(diag),暫存記憶體,重開App要再登入")
        }
        return verified289
    }

    private func load(_ provider: CloudProvider) -> Token? {
        let keychainToken = Keychain.load(
            account: provider.keychainAccount289).flatMap {
            try? JSONDecoder().decode(Token.self, from: $0)
        }
        let fileToken290 = TokenFile290.load(provider.rawValue).flatMap {
            try? JSONDecoder().decode(Token.self, from: $0)
        }
        let memoryToken = [memoryToken288[provider.rawValue], fileToken290]
            .compactMap { $0 }
            .max { $0.expiresAt < $1.expiresAt }
        // v1-289 兩邊都有就用較新嗰份:refresh後Keychain存唔入嗰陣,
        // 舊Keychain token唔好蓋過記憶體入面新token。
        switch (keychainToken, memoryToken) {
        case let (stored?, memory?):
            return memory.expiresAt > stored.expiresAt ? memory : stored
        case let (stored?, nil):
            return stored
        case let (nil, memory?):
            return memory
        case (nil, nil):
            return nil
        }
    }

    // MARK: Google Drive (appDataFolder, REST v3)

    private func driveFileID(accessToken: String,
                             name: String = CloudConfig.backupFileName) async throws -> String? {
        var c = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        c.queryItems = [
            .init(name: "spaces", value: "appDataFolder"),
            .init(name: "q", value: "name='\(name)'"),
            .init(name: "fields", value: "files(id,name,modifiedTime)"),
        ]
        var req = URLRequest(url: c.url!)
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        let obj = try await jsonRequest(req)
        let files = obj["files"] as? [[String: Any]] ?? []
        return files.first?["id"] as? String
    }

    private func driveUpload(_ data: Data, accessToken: String) async throws {
        if let fileID = try await driveFileID(accessToken: accessToken) {
            var c = URLComponents(
                string: "https://www.googleapis.com/upload/drive/v3/files/\(fileID)")!
            c.queryItems = [.init(name: "uploadType", value: "media")]
            var req = URLRequest(url: c.url!)
            req.httpMethod = "PATCH"
            req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = data
            _ = try await jsonRequest(req)
        } else {
            let boundary = "dayday-\(UUID().uuidString)"
            var c = URLComponents(
                string: "https://www.googleapis.com/upload/drive/v3/files")!
            c.queryItems = [.init(name: "uploadType", value: "multipart")]
            var req = URLRequest(url: c.url!)
            req.httpMethod = "POST"
            req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
            req.setValue("multipart/related; boundary=\(boundary)",
                         forHTTPHeaderField: "Content-Type")
            let metadata = #"{"name":"\#(CloudConfig.backupFileName)","parents":["appDataFolder"]}"#
            var body = Data()
            body.append("--\(boundary)\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n\(metadata)\r\n".data(using: .utf8)!)
            body.append("--\(boundary)\r\nContent-Type: application/json\r\n\r\n".data(using: .utf8)!)
            body.append(data)
            body.append("\r\n--\(boundary)--".data(using: .utf8)!)
            req.httpBody = body
            _ = try await jsonRequest(req)
        }
    }

    private func driveDownload(accessToken: String, name: String) async throws -> Data {
        guard let fileID = try await driveFileID(accessToken: accessToken, name: name) else {
            throw CloudSyncError.backupNotFound(.googleDrive)
        }
        var c = URLComponents(
            string: "https://www.googleapis.com/drive/v3/files/\(fileID)")!
        c.queryItems = [.init(name: "alt", value: "media")]
        var req = URLRequest(url: c.url!)
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        return try await dataRequest(req)
    }

    // MARK: Dropbox (App folder, API v2)

    private func dropboxUpload(_ data: Data, accessToken: String) async throws {
        var req = URLRequest(
            url: URL(string: "https://content.dropboxapi.com/2/files/upload")!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        req.setValue(
            #"{"path":"/\#(CloudConfig.backupFileName)","mode":"overwrite","mute":true}"#,
            forHTTPHeaderField: "Dropbox-API-Arg")
        req.httpBody = data
        _ = try await jsonRequest(req)
    }

    private func dropboxDownload(accessToken: String, name: String) async throws -> Data {
        var req = URLRequest(
            url: URL(string: "https://content.dropboxapi.com/2/files/download")!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        req.setValue(#"{"path":"/\#(name)"}"#, // v1-277 以前寫死backupFileName,Android檔永遠拉唔到
                     forHTTPHeaderField: "Dropbox-API-Arg")
        do {
            return try await dataRequest(req)
        } catch CloudSyncError.http(409, _) {
            throw CloudSyncError.backupNotFound(.dropbox)
        }
    }

    // MARK: HTTP helpers

    private func dataRequest(_ req: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw CloudSyncError.invalidResponse("not HTTP")
        }
        guard (200..<300).contains(http.statusCode) else {
            // v1-291 抽伺服器錯誤摘要(Google error.message /
            // Dropbox error_summary / OAuth error_description),
            // 狀態行一眼睇到邊步邊個碼,唔使估。唔含token。
            var detail291 = String(decoding: data, as: UTF8.self)
            if let obj = (try? JSONSerialization.jsonObject(with: data))
                as? [String: Any] {
                if let summary = obj["error_summary"] as? String {
                    detail291 = summary
                } else if let err = obj["error"] as? [String: Any],
                          let msg = err["message"] as? String {
                    detail291 = msg
                } else if let desc = obj["error_description"] as? String {
                    detail291 = desc
                } else if let err = obj["error"] as? String {
                    detail291 = err
                }
            }
            throw CloudSyncError.http(http.statusCode, detail291)
        }
        return data
    }

    private func jsonRequest(_ req: URLRequest) async throws -> [String: Any] {
        let data = try await dataRequest(req)
        guard let obj = try JSONSerialization.jsonObject(with: data)
                as? [String: Any] else {
            throw CloudSyncError.invalidResponse("JSON object")
        }
        return obj
    }

    // MARK: PKCE / encoding helpers

    private static func randomString(length: Int) -> String {
        let chars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return String((0..<length).map { _ in chars.randomElement()! })
    }
    private static func makeCodeVerifier() -> String { randomString(length: 64) }
    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
    private static func formEncode(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }
}

/// Separate non-isolated provider so the @MainActor CloudSync does not
/// have to satisfy the (non-isolated) presentation-context requirement.
/// ASWebAuthenticationSession calls this on the main thread.
private final class CloudPresentationProvider: NSObject,
    ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession)
        -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            let scene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
                ?? UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }.first
            return scene?.windows.first { $0.isKeyWindow }
                ?? scene?.windows.first
                ?? ASPresentationAnchor()
        }
    }
}

// MARK: - Token file fallback (v1-290 雙寫第二份)
//
// Keychain存唔入嗰陣嘅後備:App沙盒Application Support入面
// 一個檔案,completeUntilFirstUserAuthentication檔案保護
// (首次解鎖前讀唔到,同Keychain AfterFirstUnlock同級時機),
// 唔入備份明文以外嘅地方。保安弱過Keychain(冇硬件綁定),
// 所以只做後備,Keychain照寫照讀,邊份新用邊份。
private enum TokenFile290 {
    private static func url(_ provider: String) -> URL? {
        guard let dir = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return nil }
        return dir.appendingPathComponent("dayday-cloud-token-\(provider).json")
    }
    /// 寫入並讀返逐byte對,成功先回true。
    static func save(_ data: Data, _ provider: String) -> Bool {
        guard let url = url(provider) else { return false }
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true)
            try data.write(to: url, options: [
                .atomic,
                .completeFileProtectionUntilFirstUserAuthentication,
            ])
            return (try? Data(contentsOf: url)) == data
        } catch { return false }
    }
    static func load(_ provider: String) -> Data? {
        guard let url = url(provider) else { return nil }
        return try? Data(contentsOf: url)
    }
    static func delete(_ provider: String) {
        guard let url = url(provider) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

// MARK: - Keychain (tokens only; simple generic-password helper)

private enum Keychain {
    private static let service = "com.siusang.dayday.cloud"

    /// v1-289 回傳最終碼+update/add分段碼俾狀態行,唔再得一個碼估:
    /// update-25300/add非0=新item add唔入(例如-34018缺entitlement,
    /// 推測未證實);update非0非-25300=舊item改唔到。
    /// 存/讀/刪用同一service+account(查過code一致,account分provider)。
    /// Update淨改value data,唔改accessible;accessible只喺add嗰陣定
    /// AfterFirstUnlockThisDeviceOnly:首次解鎖後背景都讀到,
    /// 未首次解鎖讀唔到係-25308,唔係今次影相嘅-25300。
    static func save(_ data: Data, account: String) -> (OSStatus, String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let st = SecItemUpdate(query as CFDictionary,
                               [kSecValueData as String: data] as CFDictionary)
        if st == errSecSuccess { return (st, "update\(st)") }
        if st == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] =
                kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addSt = SecItemAdd(add as CFDictionary, nil)
            return (addSt, "update\(st)/add\(addSt)")
        }
        return (st, "update\(st)")
    }

    static func loadStatus(account: String) -> (Data?, OSStatus) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let st = SecItemCopyMatching(query as CFDictionary, &item)
        guard st == errSecSuccess else { return (nil, st) }
        return (item as? Data, st)
    }

    static func load(account: String) -> Data? {
        loadStatus(account: account).0
    }

    @discardableResult
    static func delete(account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        return SecItemDelete(query as CFDictionary)
    }
}
