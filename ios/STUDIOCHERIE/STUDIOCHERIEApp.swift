//
//  STUDIOCHERIEApp.swift
//

import SwiftUI
import SwiftData

@main
struct STUDIOCHERIEApp: App {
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
                .tint(Theme.ink)
                .preferredColorScheme(.light)
        }
        .modelContainer(sharedModelContainer)
    }
}
