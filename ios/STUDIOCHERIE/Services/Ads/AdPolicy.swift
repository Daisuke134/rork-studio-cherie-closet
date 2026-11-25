//
//  AdPolicy.swift
//  STUDIO CHERIE — AdMob placement & frequency policy (pure logic, no SDK).
//
//  Rules (company rules, 2026-11-25):
//  - Free-app monetization is ads; the paid (subscribed) experience NEVER shows ads.
//  - Ads never appear during onboarding, and never on the core flows
//    (Closet registration, Suggest generation). Value first, ad after.
//  - Interstitials only at a natural break (an outfit was just saved),
//    frequency-capped. No rewarded ads: this app has no reward system.
//

import Foundation

enum AdPlacement: String, CaseIterable {
    /// Anchored adaptive banner, Inspiration tab only (browsing, non-core).
    case bannerInspiration = "banner_inspiration"
    /// Full-screen ad after an outfit save completes (natural break).
    case interstitialAfterOutfitSave = "interstitial_after_outfit_save"
    /// Native ad card at the bottom of the Profile tab.
    case nativeProfileFooter = "native_profile_footer"
}

enum AdPolicy {
    /// Master gate: subscribed users and onboarding see zero ads.
    nonisolated static func shouldShowAds(hasSubscription: Bool, hasOnboarded: Bool) -> Bool {
        !hasSubscription && hasOnboarded
    }

    /// Banner/native are static placements: allowed wherever the master gate passes.
    nonisolated static func allowsStaticPlacement(_ placement: AdPlacement,
                                                   hasSubscription: Bool,
                                                   hasOnboarded: Bool) -> Bool {
        guard shouldShowAds(hasSubscription: hasSubscription, hasOnboarded: hasOnboarded) else { return false }
        switch placement {
        case .bannerInspiration, .nativeProfileFooter: return true
        case .interstitialAfterOutfitSave: return false // event-driven only, see below
        }
    }

    // MARK: Interstitial frequency caps

    /// Minimum seconds between interstitials.
    nonisolated static let interstitialMinInterval: TimeInterval = 180
    /// Maximum interstitials per app session.
    nonisolated static let interstitialMaxPerSession = 2
    /// The user must have completed this many outfit saves (lifetime, this
    /// counter is session-scoped in v1) before the first interstitial.
    nonisolated static let interstitialMinCompletedActions = 2

    nonisolated static func allowsInterstitial(hasSubscription: Bool,
                                               hasOnboarded: Bool,
                                               completedOutfitSaves: Int,
                                               interstitialsShownThisSession: Int,
                                               secondsSinceLastInterstitial: TimeInterval?) -> Bool {
        guard shouldShowAds(hasSubscription: hasSubscription, hasOnboarded: hasOnboarded) else { return false }
        guard completedOutfitSaves >= interstitialMinCompletedActions else { return false }
        guard interstitialsShownThisSession < interstitialMaxPerSession else { return false }
        if let s = secondsSinceLastInterstitial, s < interstitialMinInterval { return false }
        return true
    }
}
