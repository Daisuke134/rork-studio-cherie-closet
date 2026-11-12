//
//  STUDIOCHERIEApp.swift
//

import SwiftUI
import SwiftData

@main
struct STUDIOCHERIEApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var subscription = ClosetSubscriptionStore()

    init() {
        // Mixpanel (shared spec: kpi-churn-event-spec-2026-11-11 §3.2/§3.3).
        // Token is delivered via the INFOPLIST_KEY_MIXPANEL_TOKEN build setting
        // (this app's Config.swift is generated and must not be edited).
        // No RevenueCat in this app: purchase ground truth comes from ASC.
        AnalyticsManager.shared.configure(token: Bundle.main.object(forInfoDictionaryKey: "MIXPANEL_TOKEN") as? String ?? "")
        AnalyticsManager.shared.trackAppOpened()
    }
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ClosetItem.self,
            Inspiration.self,
            Outfit.self,
            MaybeBuyItem.self,
            AppSettings.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(subscription)
                .tint(Theme.ink)
                .preferredColorScheme(.light)
                .task { await subscription.load() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task { await subscription.refreshEntitlement() }
                        // Issue #47: accumulate distinct open days for the review-prompt gate.
                        ReviewPromptCoordinator.shared.recordAppOpen()
                    }
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
