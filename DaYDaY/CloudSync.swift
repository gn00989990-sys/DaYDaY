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
    }
    // v1-287 還原守衛:還原前將token留喺記憶體,還原後驗證
    // Keychain仲有冇token;冇咗就寫返入去,唔俾還原食走連接。
    // (查過importData本身冇掂Keychain,呢個係保險,唔係證實根源)
    private var restoreGuard287: [String: Token] = [:]
    func beginRestoreGuard287(_ provider: CloudProvider) {
        if let token = load(provider) {
            restoreGuard287[provider.rawValue] = token
            noteStatus287(provider, "還原前:已連接,token存在")
        } else {
            noteStatus287(provider, "還原前:搵唔到token(未連接)")
        }
    }
    func endRestoreGuard287(_ provider: CloudProvider) -> Bool {
        defer { restoreGuard287[provider.rawValue] = nil }
        if load(provider) != nil {
            noteStatus287(provider, "還原後:已連接,token保留")
            return true
        }
        if let token = restoreGuard287[provider.rawValue],
           (try? save(token, for: provider)) != nil, load(provider) != nil {
            noteStatus287(provider, "還原後:token曾消失,已寫返,已連接")
            return true
        }
        noteStatus287(provider, "還原後:token冇咗,變未連接")
        return false
    }

    /// Interactive OAuth connect (system browser sheet + PKCE).
    func connect(_ provider: CloudProvider) async throws {
        let verifier = Self.makeCodeVerifier()
        let state = Self.randomString(length: 24)
        let url = try authorizeURL(provider: provider, verifier: verifier, state: state)
        let scheme = provider == .googleDrive
            ? CloudConfig.googleRedirectScheme : "dayday"
        let callback = try await authenticate(url: url, callbackScheme: scheme)
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        func value(_ name: String) -> String? {
            items.first { $0.name == name }?.value
        }
        guard value("state") == state else {
            throw CloudSyncError.invalidResponse("state mismatch")
        }
        guard let code = value("code") else {
            throw CloudSyncError.invalidResponse(value("error") ?? "no code")
        }
        var token = try await exchangeCode(provider: provider, code: code,
                                           verifier: verifier)
        // v1-286 Google唔係次次回refresh_token:以前直接覆寫,
        // 舊refresh token俾食走,1小時後又要重新登入,次次都係。
        if token.refreshToken == nil {
            token.refreshToken = load(provider)?.refreshToken
        }
        // v1-288 存完即刻讀返驗證先算連接成功(save入面做),
        // 以前狀態行喺驗證之前已寫「連接成功」,跟住先發現
        // Keychain冇token,用戶睇落前後矛盾又loop登入。
        do {
            try save(token, for: provider)
        } catch {
            // save已將token放記憶體暫存,今次開App期間照用到;
            // 明報存取錯誤碼,唔扮永久連接成功。
            noteError286(provider, "keychain save: \(error.localizedDescription)")
            throw error
        }
        noteStatus287(provider, "連接成功,已存Keychain並讀返驗證,refreshToken=\(token.refreshToken == nil ? "無" : "有")")
        noteError286(provider, "")
    }

    func disconnect(_ provider: CloudProvider) {
        memoryToken288[provider.rawValue] = nil
        Keychain.delete(account: provider.rawValue)
        noteStatus287(provider, "已中斷連接")
    }

    /// Upload backup JSON (Store.exportData()) overwriting the cloud copy.
    func uploadBackup(_ data: Data, to provider: CloudProvider) async throws {
        guard !data.isEmpty else {
            throw CloudSyncError.invalidResponse("empty backup, upload refused")
        } // v1-277 空檔唔俾覆蓋雲端
        // v1-286 唔再自動彈登入(v285嗰招實機次次斷):過期就明報,
        // 用戶撳重新連接,登入狀態保留唔刪token。
        let access = try await validAccessToken(provider)
        switch provider {
        case .googleDrive: try await driveUpload(data, accessToken: access)
        case .dropbox: try await dropboxUpload(data, accessToken: access)
        }
        UserDefaults.standard.set(Date().timeIntervalSince1970,
                                  forKey: "dayday.cloud.lastUpload.\(provider.rawValue)")
    }

    /// Download backup JSON; feed the result to Store.importData(_:).
    /// v1-276 兩份都試(Android檔+iOS檔),揀exportedAt較新嗰份;
    /// 兩份都冇先報搵唔到。
    func downloadBackup(from provider: CloudProvider) async throws -> Data {
        // v1-286 同上載:下載唔自動彈Google登入,refresh唔到就報
        // 登入已過期,token保留,用戶撳重新連接先登入。
        // v1-287 每步寫即時狀態,唔再靠估邊步斷。
        noteStatus287(provider, "下載開始:連接=\(isConnected(provider) ? "已連接" : "未連接")")
        let access = try await validAccessToken(provider)
        noteStatus287(provider, "下載:access token可用,搵備份檔")
        var found: [Data] = []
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
                access285 = try await forceRefresh286(provider)
                do {
                    switch provider {
                    case .googleDrive:
                        found.append(try await driveDownload(accessToken: access285, name: name))
                    case .dropbox:
                        found.append(try await dropboxDownload(accessToken: access285, name: name))
                    }
                } catch CloudSyncError.backupNotFound { continue }
            } catch CloudSyncError.backupNotFound {
                continue
            } catch {
                if found.isEmpty && name == CloudConfig.backupFileName { throw error }
                continue // v1-277 第一份出錯試第二份,兩份都錯先報
            }
        }
        guard !found.isEmpty else {
            noteStatus287(provider, "下載失敗:搵唔到備份檔(404)")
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
        guard let token = load(provider), let refresh = token.refreshToken else {
            throw CloudSyncError.needsReconnect(provider)
        }
        let clientID = provider == .googleDrive
            ? CloudConfig.googleClientID : CloudConfig.dropboxAppKey
        do {
            let renewed = try await postToken(provider: provider, fields: [
                "grant_type": "refresh_token",
                "refresh_token": refresh,
                "client_id": clientID,
            ], existingRefreshToken: refresh)
            try save(renewed, for: provider)
            noteError286(provider, "")
            noteStatus287(provider, "refresh成功,新access可用")
            return renewed.accessToken
        } catch {
            noteError286(provider, "refresh: \(error.localizedDescription)")
            noteStatus287(provider, "refresh失敗:\(error.localizedDescription)")
            throw CloudSyncError.needsReconnect(provider)
        }
    }
    private func validAccessToken(_ provider: CloudProvider) async throws -> String {
        guard let token = load(provider) else {
            // v1-286 有data但解唔到唔好報未連接誤導:報登入已過期
            if Keychain.load(account: provider.rawValue) != nil {
                noteError286(provider, "token decode failed")
                noteStatus287(provider, "失敗:Keychain有data但解唔到token")
                throw CloudSyncError.needsReconnect(provider)
            }
            let st288 = Keychain.loadStatus(account: provider.rawValue).1
            noteStatus287(provider, "失敗:Keychain冇token(讀取碼\(st288)),未連接")
            noteError286(provider, "keychain load status \(st288)")
            throw CloudSyncError.notConnected(provider)
        }
        noteStatus287(provider, "token存在,refresh=\(token.refreshToken == nil ? "無" : "有"),過期剩\(Int(token.expiresAt.timeIntervalSinceNow / 60))分鐘")
        // v1-286 提早10分鐘refresh,唔等過期先發現refresh唔到
        if token.expiresAt.timeIntervalSinceNow > 600 {
            return token.accessToken
        }
        if token.refreshToken != nil {
            do { return try await forceRefresh286(provider) }
            catch {
                // refresh失敗但access仲未過期就照用,唔即刻斷
                if token.expiresAt.timeIntervalSinceNow > 0 {
                    return token.accessToken
                }
                throw error
            }
        }
        if token.expiresAt.timeIntervalSinceNow > 0 {
            return token.accessToken
        }
        noteError286(provider, "no refresh token")
        noteStatus287(provider, "失敗:access過期又冇refresh token")
        throw CloudSyncError.needsReconnect(provider)
    }

    private func save(_ token: Token, for provider: CloudProvider) throws {
        // 先放記憶體暫存:Keychain出事今次開App都用到,唔loop登入
        memoryToken288[provider.rawValue] = token
        let data = try JSONEncoder().encode(token)
        var st288 = Keychain.save(data, account: provider.rawValue)
        // 存完即刻讀返逐byte對:對唔上就刪走再add一次再驗
        if st288 != errSecSuccess || Keychain.load(account: provider.rawValue) != data {
            Keychain.delete(account: provider.rawValue)
            st288 = Keychain.save(data, account: provider.rawValue)
        }
        guard st288 == errSecSuccess,
              let back288 = Keychain.load(account: provider.rawValue),
              back288 == data,
              (try? JSONDecoder().decode(Token.self, from: back288)) != nil else {
            noteStatus287(provider, "Keychain存入失敗(碼\(st288)),token暫存記憶體,重開App可能要再登入")
            throw CloudSyncError.invalidResponse("keychain save status \(st288)")
        }
    }

    private func load(_ provider: CloudProvider) -> Token? {
        if let data = Keychain.load(account: provider.rawValue),
           let token = try? JSONDecoder().decode(Token.self, from: data) {
            return token
        }
        return memoryToken288[provider.rawValue]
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
            throw CloudSyncError.http(http.statusCode,
                                      String(decoding: data, as: UTF8.self))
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

// MARK: - Keychain (tokens only; simple generic-password helper)

private enum Keychain {
    private static let service = "com.siusang.dayday.cloud"

    /// v1-288 回傳OSStatus俾狀態行顯示錯誤碼,唔再淨係true/false估。
    /// 存/讀/刪用同一service+account(查過code一致)。
    /// Update淨改value data,唔改accessible:以前update連
    /// accessible一齊改,舊item accessibility唔同時有機會
    /// update失敗(推測,未實機證實);accessible只喺add嗰陣定。
    static func save(_ data: Data, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let st = SecItemUpdate(query as CFDictionary,
                               [kSecValueData as String: data] as CFDictionary)
        if st == errSecSuccess { return st }
        if st == errSecItemNotFound {
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] =
                kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(add as CFDictionary, nil)
        }
        return st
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

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
