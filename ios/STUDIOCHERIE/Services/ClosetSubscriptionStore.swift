import StoreKit
import Observation

enum ClosetRegistrationPolicy {
    nonisolated static func allowsRegistration(itemCount: Int, hasSubscription: Bool) -> Bool {
        hasSubscription || itemCount < 30
    }
}

@MainActor
@Observable
final class ClosetSubscriptionStore {
    static let productID = "app.rork.xhozd938ie79zdqd5plem.closet.monthly"
    private var verifiedExpirationDate: Date?
    var hasSubscription: Bool { verifiedExpirationDate.map { $0 > Date() } ?? false }
    private(set) var product: Product?
    private(set) var isLoading = false
    private(set) var isPurchasing = false
    var message: String?
    @ObservationIgnored private var transactionUpdates: Task<Void, Never>?

    init() {
        transactionUpdates = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = result, transaction.productID == Self.productID {
                    await refreshEntitlement()
                    await transaction.finish()
                }
            }
        }
    }

    deinit { transactionUpdates?.cancel() }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        message = nil
        defer { isLoading = false }
        await refreshEntitlement()
        do {
            product = try await Product.products(for: [Self.productID]).first
            if product == nil { message = "月額プランを取得できませんでした。時間をおいて再試行してください。" }
        } catch {
            message = "App Storeに接続できませんでした。通信を確認して再試行してください。"
        }
    }

    func refreshEntitlement() async {
        var expiration: Date?
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil,
               !transaction.isUpgraded,
               let expires = transaction.expirationDate, expires > Date() {
                expiration = max(expiration ?? .distantPast, expires)
            }
        }
        verifiedExpirationDate = expiration
    }

    func purchase() async {
        guard let product, !isPurchasing else { return }
        isPurchasing = true
        message = nil
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let transaction) = result, transaction.productID == Self.productID else {
                    message = "購入を確認できませんでした。「購入を復元」からもう一度確認してください。"
                    return
                }
                // The verified purchase arrives before currentEntitlements catches up.
                if transaction.revocationDate == nil, !transaction.isUpgraded,
                   let expiration = transaction.expirationDate, expiration > Date() {
                    verifiedExpirationDate = expiration
                }
                await transaction.finish()
            case .pending:
                message = "購入の承認待ちです。承認が完了すると追加登録できます。"
            case .userCancelled:
                break
            @unknown default:
                message = "購入を完了できませんでした。もう一度お試しください。"
            }
        } catch {
            message = "購入を完了できませんでした。通信を確認してもう一度お試しください。"
        }
    }

    func restore() async {
        guard !isPurchasing else { return }
        isPurchasing = true
        message = nil
        defer { isPurchasing = false }
        do {
            try await AppStore.sync()
            await refreshEntitlement()
            if !hasSubscription { message = "有効な月額プランは見つかりませんでした。" }
        } catch {
            message = "購入を復元できませんでした。通信を確認して再試行してください。"
        }
    }
}
