# DaYDaY App Store 上架清單（iOS 1.126 / build 129）

> 現況誠實講：主要功能已同步至 v1-126，未編譯驗證；廣告係測試模式假廣告
> （真 AdMob 未接）、雲端同步代碼寫好但 UI 未接線、StoreKit／推薦／
> 小工具未做（詳見 README-iOS.md）。送審前決定：用呢個狀態上
> TestFlight 試，定等接線齊先正式送審。商店介紹唔好寫未有嘅功能。

## 基本
- [ ] Apple Developer Program 會籍有效（US$99/年，你已有帳號）
- [ ] App Store Connect 建 App：名稱 DaYDaY（撞名試 DaYDaY 班表月曆）、
      Bundle ID `com.siusang.dayday`、SKU 自訂（例如 `dayday-ios`）、
      主要語言繁體中文
- [ ] 類別：效率（Productivity）／工具；年齡分級 4+
- [ ] 價格：免費（之後唔可以改收費下載；刪廣告用 IAP）
- [ ] 銷售地區：跟你 Play 嗰邊決定——Play 你揀咗非 trader、唔派
      EEA／UK。Apple 呢邊如想一樣，喺 Pricing and Availability
      剔走歐盟／英國地區；若要派歐盟，要填 DSA trader 資料
      （地址電話會公開俾歐盟用戶睇），諗清楚先開

## 版本資料（1.126）
- [ ] 版本號 1.126、build 129（Codemagic 有填 APP_ID 就自動遞增，
      以 TestFlight 實際 build 為準）
- [ ] 「此版本新功能」：首次 iOS 版可寫「DaYDaY 登陸 iOS：排班
      月曆、事件提醒、日記、記數同九天氣預告。」
- [ ] 出口合規：Info.plist 已 set `ITSAppUsesNonExemptEncryption=false`
      （淨標準 HTTPS），上載嗰陣唔使再答加密問題

## 截圖（至少一組，唔好用假圖）
- [ ] iPhone 6.9"（1320×2868）或 6.7"（1290×2796）：月曆、當日事件、
      記數、天氣九天預告、備忘錄 各一張（真機／模擬器真截圖）
- [ ] iPad：project 開咗 iPhone＋iPad（1,2），要交 iPad 13"
      （2064×2752）截圖；唔想支援 iPad 就改 TARGETED_DEVICE_FAMILY
      做 1（淨 iPhone）再 build，免 iPad 截圖同適配風險
- [ ] AppIcon 1024 已包喺 Assets（唔好有透明底／圓角，Apple 自己裁）

## 商店介紹草稿（只寫已有功能）
### 繁體中文
**DaYDaY 班表月曆** — 排班、備忘、日記、記數，一個 App 搞掂。
- 排班循環自動推算（A/P/N/O 或自訂），單日改班、顏色任揀
- 香港公眾／勞工假期紅格顯示，農曆可選；多地區假期可揀
- 事件分一般／★重要／☑代辦，跨日、重覆、時間提醒
- 每日日記、備忘錄篩選
- 記數：支出收入、購物清單、每月固定開支、人工·OT 計算，互通總覽一目了然
- 即時天氣＋未來九天預告（資料來源 Open-Meteo，僅供參考，以香港天文台為準）
- 資料存喺你部機，備份匯出／匯入自己話事
關鍵字：排班,班表,月曆,備忘錄,日記,記帳,記數,假期,天氣

### English
**DaYDaY Shift Calendar** — roster, memos, diary and expenses in one app.
- Automatic shift cycle (A/P/N/O or custom), per-day overrides, custom colours
- Hong Kong public/labour holidays highlighted, optional lunar dates
- Events: normal / important / to-do, multi-day, repeating, reminders
- Daily diary and memo filters
- Expenses, shopping list, fixed monthly costs, salary & OT calculator with a linked monthly overview
- Live weather + 9-day forecast (source: Open-Meteo, for reference only)
- Your data stays on your device; export/import backup anytime
Keywords: shift,roster,calendar,memo,diary,expenses,hong kong,holiday,weather

## 隱私
- [ ] 隱私政策 URL（必填）：
      https://muse.ai/s/dayday-si-yin-zheng-ce-xgr79xzunkfxdxg/TjGf7WlvoF9sgCkAKH4HCC67JZ06B3haBLmPuh0cp9w
      （同 Android 共用嗰頁；上架前開一次確認打得開、內容涵蓋 iOS：
      定位只用於天氣、意見經 sendm8 傳送、資料本機儲存、雲端備份
      去用戶自己 Drive／Dropbox）
- [ ] App Privacy 標籤跟實際填：定位（粗略，天氣用，唔儲存）、
      用戶內容（意見收集，用戶主動傳送）；而家冇追蹤、冇廣告 SDK，
      唔好申報廣告識別碼。接 AdMob 後先加 Identifiers／Usage Data
      ＋ATT 彈窗＋更新 PrivacyInfo.xcprivacy
- [ ] PrivacyInfo.xcprivacy 已包（UserDefaults 原因 CA92.1）

## 送審前檢查
- [ ] TestFlight 真機試：首次開 App、通知權限、定位權限、加事件
      提醒、備份匯出再匯入、意見傳送、入設定假廣告彈窗
- [ ] TestFlight 驗證雲端連接／上載／下載還原（設定頁已接線）
      （下一輪接線一併處理），唔好俾審核員見到舊版號
- [ ] 廣告：而家係假廣告，審核備註講明測試模式；將來接真 AdMob
      唔好撳自己廣告
- [ ] 審核備註：說明排班循環點用、意見收集傳去邊、天氣來源
      Open-Meteo、唔使登入帳號都用到全部功能
- [ ] 支援 URL／電郵填好（App Store Connect 必填）
