## v1-276 對齊更新（2026-12-30）
- 版本 marketing 1.276、build 132，Bundle ID `com.dayday.sang` 不變。icon換Android新DAY月曆圖(全尺寸)。
- 修UI撐出框/資料走位:刪成版scaleEffect放大,闊度填滿安全區大屏最多560置中。
- 背景相:轉JPEG縮細+時間戳檔名即時刷新,主頁底色跟相不透明度變透,唔再實色遮死。
- 雲端:Android上載埋dayday-ios-backup.json,iOS下載兩份揀較新,Android格式轉換入排班/事件/日記/記數/紀念日/購物/固定/人工/班次鬧鐘(圖片喺zip入面冇跟)。
- 未能完成:iOS城鎮遊戲未移植,入唔到遊戲;未經Xcode/Codemagic編譯,IPA未出,要上Codemagic出TestFlight實測雲端拉資料/背景相/UI。

# DaYDaY iOS Pack

## v1-274 對齊更新（2026-12-29）
- 版本 marketing 1.274、build 131，Bundle ID `com.dayday.sang` 不變。
- 背景設定：設定＞背景設定揀相鋪滿主頁、可調不透明度、可移除；UI跟畫面闊度自動縮放置中（同Android自動調整位置）。
- 班次鬧鐘：每班次時間+提早0/15/30/60分，跟更表排未來60日本地通知（iOS唔可以全屏響鈴，靜音/專注可靜咗）。
- 備忘錄「已過去」超過7日隱藏（唔刪數據）。
- 章魚破圖修喺Android v1-274.apk（sheet行數跟格計，章魚4行勇者6行唔再寫死）；iOS冇城鎮遊戲，冇章魚要修。
- 誠實未對齊：Android v1-127~v1-274絕大部份係百寶袋城鎮遊戲（勇者/公會/賭場/商人/洗煉/Boss等），iOS版由頭到尾冇移植城鎮遊戲，今次冇扮補齊遊戲；要iOS有遊戲係成個遊戲重寫工程，要另外開工。AdMob/StoreKit/referral後端、全屏鬧鐘、WidgetKit照舊未接。未經Xcode/Codemagic編譯，IPA未出，要上Codemagic出TestFlight先驗到。


SwiftUI 原生 iOS 版 DaYDaY 班表月曆。**版本 1.274（build 131）**，對應
Android **v1-274**（日曆部份） 打包同步。Bundle ID: `com.siusang.dayday`（不變），
顯示名 DaYDaY，iOS 16+，Swift 5.9+，iPhone＋iPad（TARGETED_DEVICE_FAMILY 1,2）。

> ⚠️ 本 pack 喺 Linux 環境寫成，**未經 Xcode 編譯／真機測試**（Linux 冇
> Xcode，呢度編譯唔到）。第一次 Codemagic／Xcode build 可能要修少量
> compile error，請預留時間，error 截圖返嚟可跟進。CloudSync 同
> AdsManager 新代碼同樣未經真機驗證（見下）。

## 誠實同步狀態（重要，唔好誤會成全功能對齊）

今次已將主要功能同步至 Android v1-126（見下），但未經 Xcode 編譯／真機測試；AdMob SDK、StoreKit、referral 後端等仍未接。

### 今次已同步（v1-126 打包）
- 版本：`MARKETING_VERSION 1.126`、`CURRENT_PROJECT_VERSION 129`
  （Debug＋Release 兩個 config），bundle ID 不變。
- **廣告（AdsManager.swift）**：跟 Android 一樣真廣告斷開、測試模式
  假廣告——入設定 90 秒內免費重入、漸進計數門檻
  15→13→10→8→6→5（兩日冇計數廣告門檻升一級）、第一個假廣告彈窗
  撳掣免費刪廣告（測試用，唔寫永久付費旗標）、淡 ✕ 唔批。冇 AdMob
  SDK、冇假 ID；iOS AdMob 上線步驟寫齊喺檔案頭。
  ⚠️ 計數入口 `recordCountingAction(...)` 已寫好但**未接線**（加事件／
  紀念日／預購／記數嗰啲位未 call）；入設定嗰個入口已接。
- **雲端同步（CloudSync.swift）**：Google Drive appDataFolder＋
  Dropbox App folder，ASWebAuthenticationSession＋PKCE，用返 Android
  嗰組公開 ID（冇 secret），token 存 Keychain，
  `connect / uploadBackup / downloadBackup / disconnect` async API 齊。
  備份檔名 `dayday-backup.json`，同 Android 互通。
  ⚠️ **未經 Xcode 編譯、未接真帳號測試**；設定頁已接連接／上載／下載還原／中斷按鈕，但未真機驗證。OneDrive 已刪，唔好加返。
- **Info.plist**：加咗咪高峰／語音辨識／相簿（讀＋寫）／Face ID
  廣東話用途說明（功能接線前先備好，免彈權限嗰陣 crash）；本地通知
  唔需要 background mode，所以**冇加** UIBackgroundModes（保持最少，
  審核少啲問題）；`ITSAppUsesNonExemptEncryption=false`（淨 HTTPS）。
- **PrivacyInfo.xcprivacy**：無追蹤、無第三方 SDK、UserDefaults
  原因 CA92.1；加 AdMob SDK 嗰陣要跟 Google 要求更新（檔案內有註）。
- **Codemagic**：`codemagic.yaml`（mac_mini_m2、integration 名
  `codemagic`、自動簽名 fetch、build number fallback 129、有 APP_ID
  就 TestFlight 最新＋1、IPA＋TestFlight）。TODO 位（APP_ID／beta
  group／簽名私鑰 group）標明晒，冇 secret 喺 repo。

### 已實作（v1-49 底子）
- 主頁模式：今日／今週／今月／今年切換、雙指縮放、今年 12 迷你月曆
- 月曆：排班循環、自訂班次（≤2 字元）、單獨排班覆寫、顏色自訂、
  左右撥換月、本月事件清單
- 🎉 假期節日 8 地區 2026–2027、農曆開關（`WorldHolidays.swift`）
- 事件：一般／★重要／☑代辦、本地通知提醒、地點、emoji 圖示、
  跨日、重覆
- 備忘錄篩選、逐日文字日記（📓 標記）
- 記數四分頁：記數（計數機式輸入、自訂種類、月統計）／購物清單／
  每月開支／人工·OT，互通總覽
- 天氣：Open-Meteo 即時＋九天預告、自動定位／手動 18 區
- 首次揀語言（繁口語／繁書面／简／EN，基本標籤）、主題顏色、
  備份匯出／匯入 JSON、意見收集（sendm8，同 Android 同一表單）
- 資料：Codable JSON 存 Documents（`dayday-data.json`）
- AppIcon 1024、OAuth URL schemes

### 未移植／未接（誠實清單，唔好當有）
- **AdMob SDK 本身**：未接（真廣告斷開中，見上）；付費刪廣告
  HK$78／支持開發者要接 **StoreKit** IAP＋restore purchase，未做。
- **推薦（referral）後端**：Android 有 Firebase 邀請碼系統，iOS 未接。
- **全屏鬧鐘**（開鬧鐘）：iOS 做唔到 Android 嗰種全屏鬧鐘，暫只有
  本地通知提醒；要做要另外設計（Critical Alerts 要 Apple 特批）。
- **桌面小工具 WidgetKit**、真 Speech 語音辨識（現用鍵盤聽寫＋文字分流）、
  日記 AI 去背／裁剪、收據相、完整教學系統未移植。已同步：排班四顯示模式、
  紀念日、搜索、本月事務、日記相＋分享水印、語音文字分流、記數儲存返主頁、
  天氣手動地區 session-only、主題顏色庫／隨機三色、App 鎖、GM 百寶袋螢光筆。
- 多語言只譯主要標籤，內文以繁體口語為主。

## 打包路線（你有 Apple Developer 帳號）
1. **Codemagic（推介，唔使 Mac）**：跟 `CODEMAGIC-GUIDE.md`——pack 放
   git repo 根目錄、連 repo、加 App Store Connect API 整合（名
   `codemagic`）、環境變數填簽名私鑰＋APP_ID、改 beta group、push
   觸發，自動出 IPA 上 TestFlight。
2. **自己部 Mac**：Xcode 15+ 開 `DaYDaY.xcodeproj`，Signing 揀你
   Team（Automatic），Product > Archive > Distribute App。
3. TestFlight 真機試一輪（清單見 `APPSTORE-CHECKLIST.md`），尤其
   首次開 App、通知／定位權限、備份匯出再匯入、雲端接線後嘅
   連接→上載→下載還原。
4. App Store Connect 填商店資料＋隱私標籤＋截圖，送審。
   隱私政策 URL：
   https://muse.ai/s/dayday-si-yin-zheng-ce-xgr79xzunkfxdxg/TjGf7WlvoF9sgCkAKH4HCC67JZ06B3haBLmPuh0cp9w

## 檔案
- `DaYDaY.xcodeproj` — Xcode project（手寫 pbxproj；如 Xcode 開唔到，
  建新 App project 將 `DaYDaY/` 全部檔案拖入去一樣得）
- `DaYDaY/*.swift` — 原始碼（Models / Store / Calendar / Money /
  Weather / Settings / Ads / Cloud）
- `codemagic.yaml`、`CODEMAGIC-GUIDE.md` — Codemagic 打包設定同指南
- `APPSTORE-CHECKLIST.md` — 上架清單＋中英介紹草稿
- `DaYDaY/Info.plist`、`PrivacyInfo.xcprivacy`、`Assets.xcassets`
