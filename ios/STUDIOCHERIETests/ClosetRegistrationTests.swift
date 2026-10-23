import Testing
@testable import STUDIOCHERIE

struct ClosetRegistrationTests {
    @Test func thirtiethItemIsFree() {
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 29, hasSubscription: false))
    }

    @Test func thirtyFirstItemRequiresSubscription() {
        #expect(!ClosetRegistrationPolicy.allowsRegistration(itemCount: 30, hasSubscription: false))
        #expect(!ClosetRegistrationPolicy.allowsRegistration(itemCount: 31, hasSubscription: false))
    }

    @Test func activeSubscriptionAllowsAdditionalItems() {
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 30, hasSubscription: true))
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 200, hasSubscription: true))
    }
}
