import Testing
@testable import STUDIOCHERIE

struct ClosetRegistrationTests {
    @MainActor @Test func suggestionsUseSecondaryColors() {
        let top = ClosetItem(category: .tops, colorName: "グリーン")
        top.colorNames = ["グリーン", "ホワイト"]
        let first = SuggestionEngine.suggest(for: [top]).map(\.title)
        top.colorName = "ホワイト"
        top.colorNames = ["ホワイト", "グリーン"]
        #expect(first == SuggestionEngine.suggest(for: [top]).map(\.title))
    }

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
