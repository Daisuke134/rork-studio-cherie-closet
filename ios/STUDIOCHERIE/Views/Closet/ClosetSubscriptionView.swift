import SwiftUI
import StoreKit

struct ClosetSubscriptionView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Environment(\.dismiss) private var dismiss
    @State private var selectedID: String?
    @State private var trialEligibleIDs: Set<String> = []

    private var selected: Product? {
        subscription.plans.first { $0.id == selectedID } ?? subscription.plans.first
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        EditorialHeader(kicker: "MY CLOSET", title: "もっと服を、\nクローゼットに。",
                                        subtitle: "30点まで無料でお試しいただけます。")
                        Text("プランに登録すると、登録数を気にせず服を追加でき、コーデ提案と購入前シミュレーションも使えます。")
                            .font(.mincho(16))
                        Text("背景の白化・コーデの記録は無料枠でも使えます。プランを終了しても、登録済みの服や写真は残ります。")
                            .font(.gothic(13))

                        if subscription.hasSubscription {
                            Label("プランを利用中です", systemImage: "checkmark.circle.fill")
                            Link("購読を管理する", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                        } else if let product = selected {
                            ForEach(subscription.plans, id: \.id) { plan in
                                planRow(plan, isSelected: plan.id == product.id)
                            }
                            Button {
                                Task { await subscription.purchase(product) }
                            } label: {
                                Text(subscription.isPurchasing ? "確認中…" : ctaTitle(product))
                            }
                            .buttonStyle(InkButtonStyle())
                            .disabled(subscription.isPurchasing)
                            Text(disclosure(product))
                                .font(.gothic(11))
                                .foregroundStyle(Theme.inkSoft)
                        } else if subscription.isLoading {
                            ProgressView("プランを確認しています…")
                        } else {
                            Button("プランを再取得") { Task { await subscription.load() } }
                                .buttonStyle(InkButtonStyle())
                        }

                        if let message = subscription.message {
                            Text(message).font(.gothic(13)).foregroundStyle(Theme.inkSoft)
                        }
                        Button("購入を復元") { Task { await subscription.restore() } }
                            .disabled(subscription.isPurchasing)
                        Link("プライバシーポリシー", destination: URL(string: "https://studiocherie.official.ec/privacy")!)
                        Link("利用規約", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                        Link("STUDIO CHERIE 公式サイト", destination: URL(string: "https://aniccaai.com/studio-cherie")!)
                    }
                    .padding(24)
                    .foregroundStyle(Theme.ink)
                }
            }
            .navigationTitle("プラン")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("閉じる") { dismiss() } }
            }
        }
        .task {
            await subscription.load()
            var eligible: Set<String> = []
            for plan in subscription.plans where await plan.subscription?.isEligibleForIntroOffer == true {
                eligible.insert(plan.id)
            }
            trialEligibleIDs = eligible
        }
    }

    private func isAnnual(_ product: Product) -> Bool { product.id == ClosetSubscriptionStore.annualID }

    /// Free-trial days, only when the product has a free intro offer and this Apple ID is eligible.
    private func trialDays(_ product: Product) -> Int? {
        guard trialEligibleIDs.contains(product.id),
              let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial,
              offer.period.unit == .day else { return nil }
        return offer.period.value
    }

    private func perWeek(_ product: Product) -> String {
        (product.price / 52).formatted(product.priceFormatStyle)
    }

    private func ctaTitle(_ product: Product) -> String {
        if let days = trialDays(product) { return "\(days)日間無料で始める" }
        return isAnnual(product) ? "年額\(product.displayPrice)で始める" : "月額\(product.displayPrice)で始める"
    }

    private func disclosure(_ product: Product) -> String {
        let period = isAnnual(product) ? "1年" : "1か月"
        let trial = trialDays(product).map { "\($0)日間の無料期間の後、" } ?? ""
        return "\(trial)\(period)ごとに\(product.displayPrice)で自動更新されます。購入はAppleの確認画面で確定します。更新日の24時間以上前までにApp Storeの購読管理で解約できます。"
    }

    private func planRow(_ product: Product, isSelected: Bool) -> some View {
        Button { selectedID = product.id } label: {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(isAnnual(product) ? "年額プラン" : "月額プラン").font(.mincho(16, weight: .bold))
                    if isAnnual(product) {
                        Text("週あたり\(perWeek(product))").font(.gothic(12)).foregroundStyle(Theme.inkSoft)
                    }
                    if let days = trialDays(product) {
                        Text("\(days)日間無料").font(.gothic(12)).foregroundStyle(Theme.inkSoft)
                    }
                }
                Spacer()
                Text("\(product.displayPrice) / \(isAnnual(product) ? "年" : "月")").font(.mincho(18, weight: .bold))
            }
            .padding(14)
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(isSelected ? Theme.ink : Theme.gold.opacity(0.4), lineWidth: isSelected ? 1.5 : 0.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(isAnnual(product) ? "plan_annual" : "plan_monthly")
    }
}
