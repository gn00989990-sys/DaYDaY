import Foundation
import SwiftUI
import UIKit
#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif

// MARK: - v315 真廣告(用戶定:iOS 得佢用,照用真廣告,唔用假廣告)
//
// ⚠️ 未填 iOS AdMob ID:code 入面冇現成 iOS App ID / 廣告單位 ID,
// Android ID 唔可以用喺 iOS,唔可以作 ID。所以下面三個 ID 留空
// 標明 TODO,填返真 ID 之前唔會出廣告(亦唔會出假廣告頂替)。
// 填 ID 步驟:
//   1. AdMob 後台加 iOS app「DaYDaY」(bundle com.dayday.sang),
//      開全畫面單位 + 橫額單位,攞 App ID(ca-app-pub-…~…)同
//      兩個單位 ID(ca-app-pub-…/…)。
//   2. 填入下面 iosAppID / iosInterstitialUnitID / iosBannerUnitID。
//   3. Info.plist 加 GADApplicationIdentifier = App ID,加
//      SKAdNetworkItems(跟 Google iOS 文件抄)。
// Google Mobile Ads SDK 已用 Swift Package 駁入 project.pbxproj(13.0.0起,
// code用SDK12+無GAD前綴Swift名;v315鎖11.0.0係compile fail根源),
// ID 齊先會 start SDK(冇 App ID 就 start 會 crash,所以有 guard)。
enum AdsConfig {
    static let realAdsEnabled = true
    // TODO(v315):填真 iOS AdMob ID,唔好填 Android ID / 作 ID
    static let iosAppID = ""              // ca-app-pub-…~…
    static let iosInterstitialUnitID = "" // ca-app-pub-…/… 全畫面
    static let iosBannerUnitID = ""       // ca-app-pub-…/… 橫額

    static let settingsCooldown: TimeInterval = 120  // v315 入設定120秒唔再出
    static let countingThresholds = [15, 13, 10, 8, 6, 5] // 之後停喺5
    static let thresholdRiseAfter: TimeInterval = 2 * 24 * 60 * 60
    static var configured: Bool {
        realAdsEnabled && !iosAppID.isEmpty && !iosInterstitialUnitID.isEmpty
    }
}

/// v315 門檻計數來源:事件/記數/日記/紀念日新增或修改確定各計1。
enum AdCountingSource {
    case event, expense, diary, anniversary
}

@MainActor
final class AdsManager {
    static let shared = AdsManager()
    private init() {}
    private let defaults = UserDefaults.standard
    private enum Key {
        static let lastSettingsAdAt = "dayday.ads.lastSettingsAdAt"
        static let countingCount = "dayday.ads.countingCount"
        static let thresholdIndex = "dayday.ads.thresholdIndex"
        static let lastCountingAdAt = "dayday.ads.lastCountingAdAt"
    }
    #if canImport(GoogleMobileAds)
    private var interstitial: InterstitialAd?
    private var loading = false
    private var started = false
    private let adDelegate = AdsDelegate315()
    #endif

    func startIfConfigured() {
        #if canImport(GoogleMobileAds)
        guard AdsConfig.configured, !started else { return }
        started = true
        MobileAds.shared.start(completionHandler: nil)
        preload()
        #endif
    }
    private func preload() {
        #if canImport(GoogleMobileAds)
        guard AdsConfig.configured, interstitial == nil, !loading else { return }
        loading = true
        InterstitialAd.load(with: AdsConfig.iosInterstitialUnitID,
                            request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                self.loading = false
                self.interstitial = ad
                ad?.fullScreenContentDelegate = self.adDelegate
                self.adDelegate.onDismiss = { [weak self] in
                    self?.interstitial = nil
                    self?.preload()
                }
            }
        }
        #endif
    }

    /// 入設定全畫面:120秒內唔再出。買咗去廣告(adsRemoved)唔出。
    func maybeShowSettingsInterstitial(adsRemoved: Bool) {
        guard AdsConfig.configured, !adsRemoved else { return }
        let now = Date().timeIntervalSince1970
        guard now - defaults.double(forKey: Key.lastSettingsAdAt)
                >= AdsConfig.settingsCooldown else { return }
        defaults.set(now, forKey: Key.lastSettingsAdAt)
        showInterstitial()
    }

    /// 門檻制:15>13>10>8>6>5,到門檻出全畫面,之後下一級,停喺5。
    @discardableResult
    func recordCountingAction(source: AdCountingSource, adsRemoved: Bool) -> Bool {
        guard AdsConfig.configured, !adsRemoved else { return false }
        var index = min(max(defaults.integer(forKey: Key.thresholdIndex), 0),
                        AdsConfig.countingThresholds.count - 1)
        let lastAd = defaults.double(forKey: Key.lastCountingAdAt)
        if lastAd > 0,
           Date().timeIntervalSince1970 - lastAd >= AdsConfig.thresholdRiseAfter,
           index > 0 {
            index -= 1
            defaults.set(index, forKey: Key.thresholdIndex)
            defaults.set(Date().timeIntervalSince1970, forKey: Key.lastCountingAdAt)
        }
        let count = defaults.integer(forKey: Key.countingCount) + 1
        guard count >= AdsConfig.countingThresholds[index] else {
            defaults.set(count, forKey: Key.countingCount)
            return false
        }
        defaults.set(0, forKey: Key.countingCount)
        defaults.set(min(index + 1, AdsConfig.countingThresholds.count - 1),
                     forKey: Key.thresholdIndex)
        defaults.set(Date().timeIntervalSince1970, forKey: Key.lastCountingAdAt)
        showInterstitial()
        return true
    }

    private func showInterstitial() {
        #if canImport(GoogleMobileAds)
        startIfConfigured()
        // 等轉頁/閂sheet完成先出,唔好撞 navigation transition
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, let ad = self.interstitial,
                  let top = Self.topViewController(),
                  top.presentedViewController == nil else {
                self?.preload()
                return
            }
            self.interstitial = nil
            ad.present(from: top)
        }
        #endif
    }
    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
            ?? scene?.windows.first?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

#if canImport(GoogleMobileAds)
@MainActor // v317 SDK13 delegate方法係NS_SWIFT_UI_ACTOR
private final class AdsDelegate315: NSObject, FullScreenContentDelegate {
    var onDismiss: (() -> Void)?
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { onDismiss?() }
    func ad(_ ad: FullScreenPresentingAd,
            didFailToPresentFullScreenContentWithError error: Error) { onDismiss?() }
}
private struct BannerRepresentable315: UIViewRepresentable {
    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = AdsConfig.iosBannerUnitID
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }.first { $0.isKeyWindow }?.rootViewController
        banner.load(Request())
        return banner
    }
    func updateUIView(_ uiView: BannerView, context: Context) {}
}
#endif

/// v315 橫額廣告:買咗去廣告唔顯示;ID 未填顯示標明未填ID嘅廣告位
/// (唔扮真廣告);ID 齊出真 AdMob 橫額。
struct BannerAdView315: View {
    let adsRemoved: Bool
    var body: some View {
        if !adsRemoved {
            #if canImport(GoogleMobileAds)
            if AdsConfig.configured && !AdsConfig.iosBannerUnitID.isEmpty {
                BannerRepresentable315().frame(height: 50)
            } else { placeholder315 }
            #else
            placeholder315
            #endif
        }
    }
    private var placeholder315: some View {
        HStack {
            Text("廣告").font(.caption2.bold())
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.yellow.opacity(0.85))
                .foregroundColor(.black)
                .clipShape(RoundedRectangle(cornerRadius: 4))
            Spacer()
            Text("橫額廣告位（未填 iOS AdMob ID）")
                .font(.caption).foregroundColor(.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .frame(height: 50)
        .background(Color(.secondarySystemBackground).opacity(0.92))
        .overlay(RoundedRectangle(cornerRadius: 8)
            .stroke(Color.secondary.opacity(0.35)))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .accessibilityLabel("廣告位未填ID")
    }
}
