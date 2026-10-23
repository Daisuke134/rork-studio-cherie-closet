import Foundation
import Testing
import StoreKitTest
@testable import STUDIOCHERIE

@MainActor
@Suite(.serialized)
struct ClosetSubscriptionTests {
    private func session() throws -> SKTestSession {
        let url = try #require(Bundle(for: StoreFixtureBundle.self).url(forResource: "Closet", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    @Test func verifiedPurchaseRestoreAndExpiryControlAdditionalRegistration() async throws {
        let session = try session()
        let store = ClosetSubscriptionStore()
        await store.load()
        _ = try #require(store.product)
        #expect(!store.hasSubscription)
        await store.purchase()
        #expect(store.hasSubscription)

        let restored = ClosetSubscriptionStore()
        await restored.restore()
        #expect(restored.hasSubscription)
        try session.expireSubscription(productIdentifier: ClosetSubscriptionStore.productID)
        await store.refreshEntitlement()
        #expect(!store.hasSubscription)
    }

    @Test func failedPurchaseDoesNotUnlockRegistration() async throws {
        let session = try session()
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        let store = ClosetSubscriptionStore()
        await store.load()
        _ = try #require(store.product)
        await store.purchase()
        #expect(!store.hasSubscription)
        #expect(store.message != nil)
    }
}

private final class StoreFixtureBundle {}
