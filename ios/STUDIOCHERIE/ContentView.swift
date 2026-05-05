//
//  ContentView.swift
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]

    private var settings: AppSettings {
        if let s = settingsList.first { return s }
        let s = AppSettings()
        modelContext.insert(s)
        return s
    }

    var body: some View {
        Group {
            if settings.hasOnboarded {
                RootTabView()
            } else {
                OnboardingView(settings: settings)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: settings.hasOnboarded)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [
            ClosetItem.self, Inspiration.self, Outfit.self, MaybeBuyItem.self, AppSettings.self
        ], inMemory: true)
}
