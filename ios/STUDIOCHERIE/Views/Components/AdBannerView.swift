//
//  AdBannerView.swift
//  STUDIO CHERIE — AdMob banner (Inspiration tab) + native card (Profile tab).
//
//  Both views render nothing unless the AdPolicy master gate passes
//  (free user, onboarding done) and ads are enabled in this build.
//  While the SDK has not loaded an ad, the space collapses to zero height
//  so the free experience is never blocked by an empty ad box.
//

import SwiftUI
import SwiftData

#if canImport(GoogleMobileAds)
import GoogleMobileAds

struct AdBannerView: UIViewRepresentable {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Query private var settingsList: [AppSettings]

    private var allowed: Bool {
        AdPolicy.allowsStaticPlacement(.bannerInspiration,
                                       hasSubscription: subscription.hasSubscription,
                                       hasOnboarded: settingsList.first?.hasOnboarded ?? false)
            && AdManager.adsEnabledInThisBuild
    }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = AdManager.adUnitID(for: .bannerInspiration)
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first?.windows.first?.rootViewController
        if allowed { banner.load(Request()) }
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}
}

/// Native ad card for the Profile tab footer. Shows a small "広告" label
/// above the ad content, per AdMob policy for native ads.
struct AdNativeCardView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Query private var settingsList: [AppSettings]
    @State private var nativeAd: NativeAd?
    @State private var loader: AdLoader?
    @State private var loaderDelegate: NativeLoaderDelegate?

    private var allowed: Bool {
        AdPolicy.allowsStaticPlacement(.nativeProfileFooter,
                                       hasSubscription: subscription.hasSubscription,
                                       hasOnboarded: settingsList.first?.hasOnboarded ?? false)
            && AdManager.adsEnabledInThisBuild
    }

    var body: some View {
        if allowed, let ad = nativeAd {
            VStack(alignment: .leading, spacing: 6) {
                Text("広告")
                    .font(.gothic(9, weight: .semibold))
                    .foregroundStyle(Theme.inkMute)
                if let headline = ad.headline {
                    Text(headline).font(.mincho(13)).foregroundStyle(Theme.ink)
                }
                if let body = ad.body {
                    Text(body).font(.gothic(11)).foregroundStyle(Theme.inkMute)
                }
                if let cta = ad.callToAction {
                    Text(cta)
                        .font(.gothic(11, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(Theme.card)
            .clipShape(.rect(cornerRadius: 4))
        } else {
            Color.clear.frame(height: 0)
                .onAppear { loadAd() }
        }
    }

    private func loadAd() {
        guard allowed, nativeAd == nil else { return }
        let l = AdLoader(adUnitID: AdManager.adUnitID(for: .nativeProfileFooter),
                         rootViewController: nil,
                         adTypes: [.native],
                         options: nil)
        loader = l
        let d = NativeLoaderDelegate { ad in
            Task { @MainActor in nativeAd = ad }
        }
        loaderDelegate = d // AdLoader.delegate is weak; retain for the load.
        l.delegate = d
        l.load(Request())
    }
}

final class NativeLoaderDelegate: NSObject, NativeAdLoaderDelegate {
    private let onLoad: (NativeAd) -> Void
    init(onLoad: @escaping (NativeAd) -> Void) { self.onLoad = onLoad }
    func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) { onLoad(nativeAd) }
    func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) {}
}

#else

// SDK not linked yet (e.g. design-time previews): render nothing.
struct AdBannerView: View {
    var body: some View { Color.clear.frame(height: 0) }
}

struct AdNativeCardView: View {
    var body: some View { Color.clear.frame(height: 0) }
}

#endif
