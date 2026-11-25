import XCTest
@testable import STUDIOCHERIE

final class AdPolicyTests: XCTestCase {
    // Paid experience never shows ads (company rule).
    func testSubscriberSeesNoAdsAnywhere() {
        XCTAssertFalse(AdPolicy.shouldShowAds(hasSubscription: true, hasOnboarded: true))
        XCTAssertFalse(AdPolicy.allowsStaticPlacement(.bannerInspiration, hasSubscription: true, hasOnboarded: true))
        XCTAssertFalse(AdPolicy.allowsStaticPlacement(.nativeProfileFooter, hasSubscription: true, hasOnboarded: true))
        XCTAssertFalse(AdPolicy.allowsInterstitial(hasSubscription: true, hasOnboarded: true,
                                                   completedOutfitSaves: 99,
                                                   interstitialsShownThisSession: 0,
                                                   secondsSinceLastInterstitial: nil))
    }

    // No ads during onboarding.
    func testNoAdsBeforeOnboarding() {
        XCTAssertFalse(AdPolicy.shouldShowAds(hasSubscription: false, hasOnboarded: false))
        XCTAssertFalse(AdPolicy.allowsStaticPlacement(.bannerInspiration, hasSubscription: false, hasOnboarded: false))
    }

    // Free, onboarded user: static placements allowed, interstitial is event-only.
    func testFreeUserStaticPlacements() {
        XCTAssertTrue(AdPolicy.allowsStaticPlacement(.bannerInspiration, hasSubscription: false, hasOnboarded: true))
        XCTAssertTrue(AdPolicy.allowsStaticPlacement(.nativeProfileFooter, hasSubscription: false, hasOnboarded: true))
        XCTAssertFalse(AdPolicy.allowsStaticPlacement(.interstitialAfterOutfitSave, hasSubscription: false, hasOnboarded: true))
    }

    // Interstitial caps: needs enough completed saves, session cap, min interval.
    func testInterstitialFrequencyCaps() {
        XCTAssertFalse(AdPolicy.allowsInterstitial(hasSubscription: false, hasOnboarded: true,
                                                   completedOutfitSaves: 1,
                                                   interstitialsShownThisSession: 0,
                                                   secondsSinceLastInterstitial: nil))
        XCTAssertTrue(AdPolicy.allowsInterstitial(hasSubscription: false, hasOnboarded: true,
                                                  completedOutfitSaves: 2,
                                                  interstitialsShownThisSession: 0,
                                                  secondsSinceLastInterstitial: nil))
        XCTAssertFalse(AdPolicy.allowsInterstitial(hasSubscription: false, hasOnboarded: true,
                                                   completedOutfitSaves: 5,
                                                   interstitialsShownThisSession: 0,
                                                   secondsSinceLastInterstitial: 60))
        XCTAssertFalse(AdPolicy.allowsInterstitial(hasSubscription: false, hasOnboarded: true,
                                                   completedOutfitSaves: 5,
                                                   interstitialsShownThisSession: 2,
                                                   secondsSinceLastInterstitial: 9999))
    }

    // Exactly three ad placements are designed in v1.
    func testPlacementCount() {
        XCTAssertEqual(AdPlacement.allCases.count, 3)
    }
}
