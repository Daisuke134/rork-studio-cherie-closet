//
//  AdManager.swift
//  STUDIO CHERIE — AdMob (Google Mobile Ads SDK) bootstrap + interstitials.
//
//  Ad unit IDs come from Info.plist keys (INFOPLIST_KEY_CHERIE_AD_* build
//  settings). The real AdMob app (pub-9577612143463282) was registered on
//  2026-11-25 and the real app ID + all three unit IDs are injected via
//  those build settings, so Release builds now serve live ads and
//  `isConfiguredForProduction` is true. The Google TEST IDs below remain
//  only as a safety-net fallback: if the real keys were ever missing, the
//  app falls back to test IDs and Release builds disable ads entirely
//  rather than request a live ad with a placeholder ID.
//
//  Mediation: enable networks in the AdMob console (AdMob Mediation:
//  Meta Audience Network, Unity Ads, AppLovin, ironSource, Vungle/Liftoff,
//  Mintegral, Pangle, InMobi). Each network needs its own adapter pod/SPM
//  package added next to its console setup — see
//  hidden_files/cherie-admob-2026-11-25.md for the checklist. No adapter is
//  bundled in v1 beyond AdMob itself, so v1 mediation = AdMob network only.
//

import Foundation
import UIKit

#if canImport(GoogleMobileAds)
import GoogleMobileAds
#endif
#if canImport(UserMessagingPlatform)
import UserMessagingPlatform
#endif

@MainActor
final class AdManager {
    static let shared = AdManager()
    private init() {}

    // Google's official iOS test ad unit IDs (public, from Google's docs).
    nonisolated static let testBannerID = "ca-app-pub-3940256099942544/2934735716"
    nonisolated static let testInterstitialID = "ca-app-pub-3940256099942544/4411468910"
    nonisolated static let testNativeID = "ca-app-pub-3940256099942544/3986624511"
    /// Google's sample AdMob app ID (public, from Google's docs).
    nonisolated static let sampleAppID = "ca-app-pub-3940256099942544~1458002511"

    private(set) var isStarted = false
    /// True only when real (non-test) IDs are present AND this is a Release build path.
    private(set) var isConfiguredForProduction = false

    // Session state for the interstitial frequency caps.
    private var completedOutfitSaves = 0
    private var interstitialsShownThisSession = 0
    private var lastInterstitialAt: Date?

    #if canImport(GoogleMobileAds)
    private var interstitialAd: InterstitialAd?
    #endif

    // MARK: Ad unit IDs

    static func adUnitID(for placement: AdPlacement) -> String {
        let key: String
        let test: String
        switch placement {
        case .bannerInspiration: key = "CHERIE_AD_BANNER_ID"; test = testBannerID
        case .interstitialAfterOutfitSave: key = "CHERIE_AD_INTERSTITIAL_ID"; test = testInterstitialID
        case .nativeProfileFooter: key = "CHERIE_AD_NATIVE_ID"; test = testNativeID
        }
        if let v = Bundle.main.object(forInfoDictionaryKey: key) as? String, !v.isEmpty {
            return v
        }
        return test
    }

    static var usesTestIDs: Bool {
        AdPlacement.allCases.contains { adUnitID(for: $0).hasPrefix("ca-app-pub-3940256099942544") }
    }

    /// Ads may run in Debug always (test IDs), in Release only with real IDs.
    static var adsEnabledInThisBuild: Bool {
        #if DEBUG
        return true
        #else
        return !usesTestIDs
        #endif
    }

    // MARK: Bootstrap

    /// Call once from the app entry point. Safe to call repeatedly.
    func configure() {
        guard !isStarted else { return }
        isStarted = true
        isConfiguredForProduction = Self.adsEnabledInThisBuild && !Self.usesTestIDs
        guard Self.adsEnabledInThisBuild else { return }
        requestConsentAndStart()
    }

    private func requestConsentAndStart() {
        #if canImport(UserMessagingPlatform)
        let parameters = RequestParameters()
        parameters.isTaggedForUnderAgeOfConsent = false
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if ConsentInformation.shared.formStatus == .available {
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.windows.first?.rootViewController {
                        ConsentForm.loadAndPresentIfRequired(from: root) { _ in
                            Task { @MainActor in self.startSDK() }
                        }
                        return
                    }
                }
                self.startSDK()
            }
        }
        #else
        startSDK()
        #endif
    }

    private func startSDK() {
        #if canImport(GoogleMobileAds)
        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in self?.preloadInterstitial() }
        }
        #endif
    }

    // MARK: Interstitial (after outfit save)

    /// Record a completed outfit save and present an interstitial if the
    /// frequency policy allows it. `present` needs a view controller; on
    /// SwiftUI the root controller of the first window scene is used.
    func outfitSaveCompleted(hasSubscription: Bool, hasOnboarded: Bool) {
        completedOutfitSaves += 1
        let allowed = AdPolicy.allowsInterstitial(
            hasSubscription: hasSubscription,
            hasOnboarded: hasOnboarded,
            completedOutfitSaves: completedOutfitSaves,
            interstitialsShownThisSession: interstitialsShownThisSession,
            secondsSinceLastInterstitial: lastInterstitialAt.map { Date().timeIntervalSince($0) }
        )
        guard allowed, Self.adsEnabledInThisBuild else { return }
        #if canImport(GoogleMobileAds)
        guard let ad = interstitialAd,
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first?.rootViewController else { return }
        interstitialAd = nil
        interstitialsShownThisSession += 1
        lastInterstitialAt = Date()
        ad.present(from: root)
        preloadInterstitial()
        #endif
    }

    private func preloadInterstitial() {
        #if canImport(GoogleMobileAds)
        let request = Request()
        InterstitialAd.load(with: Self.adUnitID(for: .interstitialAfterOutfitSave),
                            request: request) { [weak self] ad, _ in
            Task { @MainActor in self?.interstitialAd = ad }
        }
        #endif
    }
}
