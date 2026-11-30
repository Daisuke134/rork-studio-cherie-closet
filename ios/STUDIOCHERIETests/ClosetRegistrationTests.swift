import Testing
@testable import STUDIOCHERIE

struct ClosetRegistrationTests {
    @Test func everythingIsFreeForNow() {
        #expect(ClosetRegistrationPolicy.everythingFree)
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 0, hasSubscription: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 30, hasSubscription: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 31, hasSubscription: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 200, hasSubscription: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(itemCount: 200, hasSubscription: true))
    }

    @Test func paidCapStillAppliesWhenEverythingFreeIsOff() {
        #expect(ClosetRegistrationPolicy.allowsRegistration(
            itemCount: 29, hasSubscription: false, everythingFree: false))
        #expect(!ClosetRegistrationPolicy.allowsRegistration(
            itemCount: 30, hasSubscription: false, everythingFree: false))
        #expect(!ClosetRegistrationPolicy.allowsRegistration(
            itemCount: 31, hasSubscription: false, everythingFree: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(
            itemCount: 30, hasSubscription: true, everythingFree: false))
        #expect(ClosetRegistrationPolicy.allowsRegistration(
            itemCount: 200, hasSubscription: true, everythingFree: false))
    }
}
