import SwiftUI
import StoreKit

struct ClosetSubscriptionView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        EditorialHeader(kicker: "MY CLOSET", title: "もっと服を、\nクローゼットに。",
                                        subtitle: ClosetRegistrationPolicy.everythingFree
                                        ? "いまはすべて無料でご利用いただけます。"
                                        : "30点まで無料でお試しいただけます。")
                        if ClosetRegistrationPolicy.everythingFree {
                            Text("登録数の上限はありません。コーデの記録も、背景の白化も、そのままお使いください。")
                                .font(.mincho(16))
                        } else {
                        Text("31点目からは月額プランで、登録数を気にせず服を追加できます。")
                            .font(.mincho(16))
                        Text("背景の白化・コーデの記録は無料枠でも使えます。プランを終了しても、登録済みの服や写真は残ります。")
                            .font(.gothic(13))
                        }

                        if ClosetRegistrationPolicy.everythingFree {
                            Label("いまはすべて無料です", systemImage: "checkmark.circle.fill")
                        } else if subscription.hasSubscription {
                            Label("月額プランを利用中です", systemImage: "checkmark.circle.fill")
                            Link("購読を管理する", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                                .simultaneousGesture(TapGesture().onEnded {
                                    AnalyticsManager.shared.trackSubscriptionManagementOpened()
                                })
                        } else if let product = subscription.product {
                            Text("\(product.displayPrice) / 月")
                                .font(.mincho(28, weight: .bold))
                            Button {
                                Task { await subscription.purchase() }
                            } label: {
                                Text(subscription.isPurchasing ? "確認中…" : "月額\(product.displayPrice)で登録を続ける")
                            }
                            .buttonStyle(InkButtonStyle())
                            .disabled(subscription.isPurchasing)
                            Text("1か月ごとに自動更新されます。購入はAppleの確認画面で確定します。更新日の24時間以上前までにApp Storeの購読管理で解約できます。")
                                .font(.gothic(11))
                                .foregroundStyle(Theme.inkSoft)
                        } else if subscription.isLoading {
                            ProgressView("月額プランを確認しています…")
                        } else {
                            Button("月額プランを再取得") { Task { await subscription.load() } }
                                .buttonStyle(InkButtonStyle())
                        }

                        if !ClosetRegistrationPolicy.everythingFree, let message = subscription.message {
                            Text(message).font(.gothic(13)).foregroundStyle(Theme.inkSoft)
                        }
                        if !ClosetRegistrationPolicy.everythingFree {
                        Button("購入を復元") { Task { await subscription.restore() } }
                            .disabled(subscription.isPurchasing)
                        }
                        Link("プライバシーポリシー", destination: URL(string: "https://studiocherie.official.ec/privacy")!)
                        Link("利用規約", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("STUDIO CHERIE 公式サイト", destination: URL(string: "https://aniccaai.com/studio-cherie")!)
                    }
                    .padding(24)
                    .foregroundStyle(Theme.ink)
                }
            }
            .navigationTitle(ClosetRegistrationPolicy.everythingFree ? "ご利用プラン" : "月額プラン")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("閉じる") { dismiss() } }
            }
        }
        .task { if !ClosetRegistrationPolicy.everythingFree { await subscription.load() } }
        .onAppear {
            AnalyticsManager.shared.trackScreenViewed(
                screenName: ClosetRegistrationPolicy.everythingFree ? "plan_free" : "paywall"
            )
            if !ClosetRegistrationPolicy.everythingFree {
                AnalyticsManager.shared.trackPaywallShown(
                    paywallId: ClosetSubscriptionStore.productID,
                    placement: "closet_limit"
                )
            }
        }
    }
}
