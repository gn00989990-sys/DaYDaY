# DaYDaY Codemagic 打包指南（iOS 1.126 / build 129）

用 Codemagic 雲端 Mac 打包 IPA 兼自動上 TestFlight，唔使自己部 Mac 長開。
Android 唔經 Codemagic：Android 專案係手動 build（冇 Gradle），release AAB
喺本機整，再人手上載 Play Console。

> ⚠️ 呢份 pack 喺 Linux 寫成，未經 Xcode 編譯。第一次 Codemagic build
> 就係第一次真編譯，有 compile error 唔出奇——將 log 截圖返嚟跟進。

## 前提
- Apple Developer 帳號（你已有），App Store Connect 入面已建 DaYDaY
  （Bundle ID `com.siusang.dayday`，同 Xcode project 一致；未建就先去
  App Store Connect → Apps → + → New App，平台 iOS、名稱 DaYDaY、
  Bundle ID 揀 `com.siusang.dayday`、SKU 自訂例如 `dayday-ios`）
- 一個 git repo（GitHub／GitLab／Bitbucket 都得）

## 1. 將 pack 放上 repo
1. 將 `dayday-ios/` 入面**全部內容**（`codemagic.yaml`、
   `DaYDaY.xcodeproj/`、`DaYDaY/`、各 .md）放喺 repo **根目錄**，
   唔好再包多一層資料夾（唔好 commit `DaYDaY-iOS-pack.zip` 都得）
2. commit + push 去 `main` 分支

## 2. Codemagic 連 repo
1. codemagic.io 登入（用 GitHub 帳號最方便）
2. Add application → 揀你個 repo → 揀 **codemagic.yaml** 設定方式
   （唔好揀 Workflow Editor，yaml 先係呢份設定）

## 3. App Store Connect 整合（簽名＋上載）
1. App Store Connect → Users and Access → Integrations →
   App Store Connect API → Generate API Key（角色 App Manager）
2. 下載 `.p8` 檔（只可下載一次，收好），記低 Issuer ID 同 Key ID
3. Codemagic → Teams → Integrations → App Store Connect →
   新增整合，名填 **`codemagic`**（同 `codemagic.yaml` 入面一致；
   用其他名就要改 yaml 嗰行），填 Issuer ID、Key ID、上載 `.p8`
4. 簽名證書私鑰：Codemagic → Environment variables 建 group
   `dayday_signing`，加 `CERTIFICATE_PRIVATE_KEY`（你 distribution
   證書嘅私鑰 .pem 內容；冇嘅話跟 Codemagic 文件用 openssl 生成一條，
   之後 fetch-signing-files 會用佢建證書）。加好之後喺 yaml
   `environment` 取消註解 `groups: - dayday_signing`
   ⚠️ 私鑰同 `.p8` 只放 Codemagic UI，**唔好寫入 yaml 或 repo**

## 4. 改 yaml 入面 TODO
- `APP_ID`：喺 Codemagic Environment variables 加你 App Store Connect
  嘅數字 App ID（App Information → Apple ID 嗰串數字），build number
  就會自動用 TestFlight 最新＋1；未填就用 fallback **129**
  （同 project 嘅 CURRENT_PROJECT_VERSION 一致）
- `beta_groups`：改做你 TestFlight 測試群組名（預設寫咗
  `Internal Testers`，你個群組唔係呢個名就要改）；或者成段刪走，
  只上載、之後喺 App Store Connect 人手加測試者
- `submit_to_app_store: false` 保持唔自動送審，TestFlight 試好先人手送

## 5. 觸發 build
- Push 去 `main` 自動觸發 `ios-testflight` workflow（mac_mini_m2）
- 或者 Codemagic 頁面撳 Start new build 手動觸發
- 成功產出 IPA＋dSYM（Artifacts 下載），自動上 TestFlight 俾
  beta group；App Store Connect 處理完（幾分鐘至半粒鐘）先見到 build

## 6. TestFlight 真機驗證（第一次尤其重要）
- [ ] 裝到、開到、首次揀語言、月曆／加事件／記數／天氣正常
- [ ] 入設定彈假廣告（測試模式）；撳「免費刪除廣告」之後唔再彈
      （刪 App 重裝可再試第一次彈窗；淡 ✕ 唔批、之後再入設定
      90 秒後會再彈普通假廣告）
- [ ] 通知權限＋事件提醒準時響；定位權限＋天氣
- [ ] 備份匯出再匯入還原到
- [ ] 雲端同步：設定頁已接線，代碼喺
      CloudSync.swift；接線之後先試 Drive／Dropbox
      連接→上載→下載還原，試好先同用戶講有雲端同步

## 常見問題
- **`environment -> integrations extra fields not permitted`／
  `auth -> "integration" requires workflow -> integrations`**：
  `integrations` 要放喺 workflow 層（同 `environment` 同級），
  唔可以放入 `environment` 入面。已修正版 yaml 已經咁放，
  用新版覆蓋 repo 根目錄嗰份再 push 就得，唔使改其他嘢
- **搵唔到 scheme**：pack 已附 shared scheme
  （`DaYDaY.xcodeproj/xcshareddata/xcschemes/DaYDaY.xcscheme`），
  確保有 commit 上 repo
- **簽名失敗**：多數係整合名唔對、`.p8`／Issuer／Key ID 填錯，
  或 Bundle ID 喺 Apple Developer 未註冊（Certificates, Identifiers
  & Profiles → Identifiers 加 `com.siusang.dayday`）
- **build number 重覆**：TestFlight 唔收重覆 build；填好 APP_ID
  自動遞增，或者每次人手改 `CURRENT_PROJECT_VERSION`
- **compile error**：第一次真編譯，睇 log 第一條 error，截圖返嚟修；
  唔好自己亂改簽名設定
- 免費額度：Codemagic 免費 plan 每月有 macOS build 分鐘，
  用晒要等下月或升級，留意用量
