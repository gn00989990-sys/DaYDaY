import Foundation
import UIKit

// MARK: - Ads (synced with Android v1-126 behaviour, real ads DISCONNECTED)
//
// Android parity (v1-101…v1-126):
//   * Real AdMob is disconnected for now ("測試模式免費" unified switch).
//     No Google Mobile Ads SDK, no App ID / unit ID in this build — and
//     never put fake/placeholder IDs in. Android IDs do NOT work on iOS.
//   * Test mode shows a FAKE interstitial instead of a real ad:
//       - Entering Settings （工具箱）: at most once per 90 seconds
//         (free re-entry inside 90s).
//       - Progressive counting: new event / anniversary / 預購 / 記數
//         each count 1 (edits do NOT count, exempt sources skip).
//         Threshold steps down 15 → 13 → 10 → 8 → 6 → 5 (stays at 5);
//         after 2 days with no counting ad the threshold rises one step.
//       - The FIRST fake ad is a popup that grants test-mode ad removal
//         when the grant button is tapped; the faint ✕ dismisses it
//         WITHOUT granting. Test removal is stored separately and never
//         writes the permanent/paid `adsRemoved` flag.
//   * Paid ad removal (HK$78, StoreKit — not wired yet), referral removal
//     and developer removal are separate sources on Android; here the
//     caller passes the permanent flag in as `adsRemoved`.
//   * Never state exact ad counts/thresholds in the paid-removal dialog
//     shown to users (owner's choice on Android).
//
// To switch real iOS ads ON at formal launch (owner's 正式上架備忘 #1:
// 將廣告連返上線，需課金解鎖）:
//   1. AdMob console → add an iOS app "DaYDaY" (bundle com.siusang.dayday)
//      → create an interstitial unit. You get an iOS App ID
//      (ca-app-pub-…~…) and unit ID (ca-app-pub-…/…).
//   2. Xcode → File > Add Package Dependencies >
//      https://github.com/googleads/swift-package-manager-google-mobile-ads
//      → add GoogleMobileAds + GoogleUserMessagingPlatform to the target.
//   3. Info.plist → add GADApplicationIdentifier = iOS App ID, plus
//      SKAdNetworkItems copied from Google's current iOS docs, and
//      NSUserTrackingUsageDescription if you request ATT.
//   4. Fill AdsConfig.iosAppID / iosInterstitialUnitID below, set
//      realAdsEnabled = true and testModeFakeAds = false, then implement
//      the #if canImport(GoogleMobileAds) block (UMP consent →
//      MobileAds.shared.start() → preload InterstitialAd → present from
//      top view controller; on dismiss/failure just continue — the
//      underlying screen is already visible).
//   5. Update PrivacyInfo.xcprivacy + App Store Connect App Privacy
//      labels (Identifiers / Usage Data) per Google's SDK manifest, and
//      link the app in AdMob once the production listing exists
//      (closed/TestFlight builds cannot complete AdMob app review).
//   6. NEVER tap your own real ads while testing — use test mode /
//      AdMob test devices only.
enum AdsConfig {
    /// Master switch mirroring Android's single test-mode-free constant.
    /// Flip both at formal launch once the steps above are done.
    static let realAdsEnabled = false
    static let testModeFakeAds = true

    static let iosAppID = ""             // ca-app-pub-…~… (create iOS app in AdMob)
    static let iosInterstitialUnitID = "" // ca-app-pub-…/… (iOS interstitial unit)

    static let settingsCooldown: TimeInterval = 90          // seconds
    static let countingThresholds = [15, 13, 10, 8, 6, 5]  // steps down, stays at 5
    static let thresholdRiseAfter: TimeInterval = 2 * 24 * 60 * 60  // 2 days
}

/// Sources that feed the progressive counter. Only NEW items count;
/// edits never call this. `.exempt` = sources Android exempts.
enum AdCountingSource {
    case newEvent, newAnniversary, newPreorder, newExpense
    case exempt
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
        static let firstFakeShown = "dayday.ads.firstFakeShown"
        static let testAdsRemoved = "dayday.ads.testAdsRemoved"
    }

    /// Test-mode removal granted by the first fake-ad popup.
    /// Deliberately separate from the permanent/paid flag.
    var testAdsRemoved: Bool {
        get { defaults.bool(forKey: Key.testAdsRemoved) }
        set { defaults.set(newValue, forKey: Key.testAdsRemoved) }
    }

    private var adsActive: Bool {
        AdsConfig.testModeFakeAds || (AdsConfig.realAdsEnabled
            && !AdsConfig.iosInterstitialUnitID.isEmpty)
    }

    // MARK: Settings-entry interstitial (90s free re-entry)

    /// Call when entering Settings/工具箱. `adsRemoved` is the permanent
    /// (paid/referral/developer) flag from app settings.
    func maybeShowSettingsInterstitial(adsRemoved: Bool) {
        guard adsActive, !adsRemoved, !testAdsRemoved else { return }
        let now = Date().timeIntervalSince1970
        let last = defaults.double(forKey: Key.lastSettingsAdAt)
        guard now - last >= AdsConfig.settingsCooldown else { return }
        defaults.set(now, forKey: Key.lastSettingsAdAt)
        showInterstitial()
    }

    // MARK: Progressive counting interstitial

    /// Call after a NEW event/anniversary/預購/記數 is created.
    /// Returns true if an interstitial was shown.
    @discardableResult
    func recordCountingAction(source: AdCountingSource, adsRemoved: Bool) -> Bool {
        guard source != .exempt, adsActive, !adsRemoved, !testAdsRemoved
        else { return false }

        var index = min(max(defaults.integer(forKey: Key.thresholdIndex), 0),
                        AdsConfig.countingThresholds.count - 1)
        // Threshold rises one step after 2 days with no counting ad.
        let lastAd = defaults.double(forKey: Key.lastCountingAdAt)
        if lastAd > 0,
           Date().timeIntervalSince1970 - lastAd >= AdsConfig.thresholdRiseAfter,
           index > 0 {
            index -= 1
            defaults.set(index, forKey: Key.thresholdIndex)
            // Restart the 2-day clock so it rises at most one step per
            // quiet period instead of snapping back to 15 at once.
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

    // MARK: Presentation

    private func showInterstitial() {
        if AdsConfig.realAdsEnabled, !AdsConfig.iosInterstitialUnitID.isEmpty {
            #if canImport(GoogleMobileAds)
            // TODO at launch (see header step 4): present the preloaded
            // InterstitialAd from Self.topViewController(); reload after
            // dismiss. Until the SDK is added this branch is a no-op and
            // testModeFakeAds should stay true.
            #endif
            return
        }
        guard AdsConfig.testModeFakeAds else { return }
        let isFirst = !defaults.bool(forKey: Key.firstFakeShown)
        defaults.set(true, forKey: Key.firstFakeShown)
        // Small delay so we never present during a navigation transition
        // (Settings calls this from onAppear).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard let self, let top = Self.topViewController(),
                  top.presentedViewController == nil else { return }
            let fake = FakeAdViewController(isFirst: isFirst) { granted in
                if granted { self.testAdsRemoved = true }
            }
            fake.modalPresentationStyle = .fullScreen
            top.present(fake, animated: true)
        }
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

/// Fake test-mode interstitial. First showing = grant popup: the grant
/// button turns on test-mode ad removal; the faint ✕ dismisses without
/// granting (Android parity). Later showings are a plain fake ad.
private final class FakeAdViewController: UIViewController {
    private let isFirst: Bool
    private let onFinish: (Bool) -> Void

    init(isFirst: Bool, onFinish: @escaping (Bool) -> Void) {
        self.isFirst = isFirst
        self.onFinish = onFinish
        super.init(nibName: nil, bundle: nil)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        let title = UILabel()
        title.text = isFirst ? "🎁 測試模式免費" : "廣告（測試模式）"
        title.font = .boldSystemFont(ofSize: 28)
        title.textAlignment = .center

        let body = UILabel()
        body.numberOfLines = 0
        body.textAlignment = .center
        body.textColor = .secondaryLabel
        body.text = isFirst
            ? "而家係測試模式，撳下面個掣即刻免費刪除廣告（測試用，唔影響正式付費狀態）。"
            : "呢度將來會出真廣告，而家測試模式顯示假廣告，唔會產生任何收益。"

        let stack = UIStackView(arrangedSubviews: [title, body])
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        if isFirst {
            let grant = UIButton(type: .system)
            grant.setTitle("✓ 免費刪除廣告（測試模式）", for: .normal)
            grant.titleLabel?.font = .boldSystemFont(ofSize: 18)
            grant.backgroundColor = .systemRed
            grant.setTitleColor(.white, for: .normal)
            grant.layer.cornerRadius = 12
            grant.addTarget(self, action: #selector(grantTapped), for: .touchUpInside)
            grant.heightAnchor.constraint(equalToConstant: 52).isActive = true
            stack.addArrangedSubview(grant)
        }

        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
        ])

        // Faint ✕ top-right: dismisses without granting (first popup) /
        // closes the fake ad (later showings).
        let close = UIButton(type: .system)
        close.setTitle("✕", for: .normal)
        close.setTitleColor(.tertiaryLabel, for: .normal)
        close.titleLabel?.font = .systemFont(ofSize: 20)
        close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        close.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(close)
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            close.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    @objc private func grantTapped() {
        onFinish(true)
        dismiss(animated: true)
    }
    @objc private func closeTapped() {
        onFinish(false)
        dismiss(animated: true)
    }
}
