import SwiftUI
import Testing
@testable import STUDIOCHERIE

@MainActor
struct AppRevisitTests {
    @Test func countsOnlyReturnsAfterTheWholeAppWasInBackground() {
        var revisit = AppRevisit()
        let phases: [ScenePhase] = [
            .background, .inactive, .active, .active, .inactive, .active,
            .inactive, .background, .background, .inactive, .active, .active,
            .background, .active
        ]
        let returns = phases.indices.filter { revisit.shouldTrackOpen(on: phases[$0]) }
        #expect(returns == [10, 13])
    }
}
