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
        try #require(session.disableDialogs, "StoreKitTest must accept its local configuration before StoreKit APIs run")
        return session
    }

    @Test func verifiedPurchaseRestoreAndExpiryControlAdditionalRegistration() async throws {
        let session = try session()
        let store = ClosetSubscriptionStore()
        await store.load()
        _ = try #require(store.product)
        #expect(!store.hasSubscription)
        await store.purchase(try #require(store.product))
        #expect(store.hasSubscription)
        #expect(store.message == nil)

        let restored = ClosetSubscriptionStore()
        await restored.restore()
        #expect(restored.hasSubscription)
        try session.expireSubscription(productIdentifier: ClosetSubscriptionStore.productID)
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while store.hasSubscription && clock.now < deadline {
            await store.refreshEntitlement()
            if store.hasSubscription { try await Task.sleep(for: .milliseconds(20)) }
        }
        #expect(!store.hasSubscription)
    }

    @Test func failedPurchaseDoesNotUnlockRegistration() async throws {
        let session = try session()
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        let store = ClosetSubscriptionStore()
        await store.load()
        _ = try #require(store.product)
        await store.purchase(try #require(store.product))
        #expect(!store.hasSubscription)
        #expect(store.message != nil)
    }
}

@MainActor
@Suite(.serialized)
struct AnnualPlanTests {
    private func session() throws -> SKTestSession {
        let url = try #require(Bundle(for: StoreFixtureBundle.self).url(forResource: "Closet", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        return session
    }

    @Test func loadsBothPlansWithAnnualFirst() async throws {
        _ = try session()
        let store = ClosetSubscriptionStore()
        await store.load()
        #expect(store.plans.map(\.id) == [ClosetSubscriptionStore.annualID, ClosetSubscriptionStore.monthlyID])
        #expect(store.annualProduct != nil)
    }

    @Test func annualPurchaseUnlocksPremium() async throws {
        _ = try session()
        let store = ClosetSubscriptionStore()
        await store.load()
        let annual = try #require(store.annualProduct)
        await store.purchase(annual)
        #expect(store.hasSubscription)
        #expect(PremiumAccess.allows(.outfitSuggestions, hasSubscription: store.hasSubscription))
    }

    @Test func premiumFeaturesNeedASubscription() {
        for feature in PremiumFeature.allCases {
            #expect(!PremiumAccess.allows(feature, hasSubscription: false))
            #expect(PremiumAccess.allows(feature, hasSubscription: true))
        }
    }
}

private final class StoreFixtureBundle {}
