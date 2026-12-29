import SwiftUI

struct AppRevisit {
    private var lastPhase: ScenePhase?

    mutating func shouldTrackOpen(on phase: ScenePhase) -> Bool {
        if phase == .background && lastPhase == .active {
            lastPhase = .background
        }
        guard phase == .active else { return false }
        defer { lastPhase = .active }
        return lastPhase == .background
    }
}
