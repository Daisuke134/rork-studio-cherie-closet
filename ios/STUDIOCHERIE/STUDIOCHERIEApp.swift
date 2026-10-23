//
//  STUDIOCHERIEApp.swift
//

import SwiftUI
import SwiftData

@main
struct STUDIOCHERIEApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var subscription = ClosetSubscriptionStore()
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
                    if phase == .active { Task { await subscription.refreshEntitlement() } }
                }
        }
        .modelContainer(sharedModelContainer)
    }
}
