//
//  STUDIOCHERIEApp.swift
//

import SwiftUI
import SwiftData

@main
struct STUDIOCHERIEApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var revisit = AppRevisit()
    @State private var subscription = ClosetSubscriptionStore()

    /// iCloud private database holding the closet. Survives app deletion:
    /// reinstalling on a device signed in to the same iCloud account restores everything.
    private static let cloudContainerID = "iCloud.app.rork.xhozd938ie79zdqd5plem"
    private static let legacyMigrationKey = "didMigrateLegacyClosetStore"

    init() {
        // Mixpanel (shared spec: kpi-churn-event-spec-2026-11-11 §3.2/§3.3).
        // Token is delivered via the INFOPLIST_KEY_MIXPANEL_TOKEN build setting
        // (this app's Config.swift is generated and must not be edited).
        // No RevenueCat in this app: purchase ground truth comes from ASC.
        AnalyticsManager.shared.configure(token: Bundle.main.object(forInfoDictionaryKey: "MIXPANEL_TOKEN") as? String ?? "")
        AnalyticsManager.shared.trackAppOpened()
    }
    static var storeSchema: Schema {
        Schema([
            ClosetItem.self,
            Inspiration.self,
            Outfit.self,
            MaybeBuyItem.self,
            AppSettings.self,
        ])
    }

    var sharedModelContainer: ModelContainer = {
        let schema = STUDIOCHERIEApp.storeSchema
        if STUDIOCHERIEApp.hasICloudEntitlement {
            // Primary: SwiftData backed by the user's private iCloud database.
            // Named store "synced" keeps it separate from the legacy default.store.
            let cloud = ModelConfiguration(
                "synced",
                schema: schema,
                cloudKitDatabase: .private(STUDIOCHERIEApp.cloudContainerID)
            )
            do {
                let container = try ModelContainer(for: schema, configurations: [cloud])
                STUDIOCHERIEApp.migrateLegacyStoreIfNeeded(into: container, schema: schema)
                return container
            } catch {
                // Fall through to the local store below.
            }
        }
        // Local-only store: unsigned/simulator builds (no entitlements embedded) and any
        // environment where the iCloud capability is not yet enabled on the App ID.
        // Core Data + CloudKit crashes asynchronously without the entitlement, so the
        // cloud configuration must never be attempted in that case.
        do {
            let local = ModelConfiguration("synced", schema: schema, isStoredInMemoryOnly: false)
            let container = try ModelContainer(for: schema, configurations: [local])
            // Legacy default.store must be carried over here too, otherwise updating
            // from a pre-sync build loses items and the onboarding flag.
            STUDIOCHERIEApp.migrateLegacyStoreIfNeeded(into: container, schema: schema)
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    /// True only when this binary embeds the iCloud container entitlement.
    /// Signed builds embed the entitlements plist in the code signature; unsigned
    /// simulator builds (CI) embed nothing, so this returns false there.
    /// (SecTask* APIs are macOS-only, so the binary is scanned directly.)
    private static var hasICloudEntitlement: Bool {
        guard let path = Bundle.main.executablePath,
              let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe)
        else { return false }
        return data.range(of: Data("com.apple.developer.icloud-container-identifiers".utf8)) != nil
    }

    /// One-time copy of pre-sync data (default.store) into the synced store.
    /// The legacy file is left in place; the flag prevents repeated imports.
    private static func migrateLegacyStoreIfNeeded(into container: ModelContainer, schema: Schema) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: legacyMigrationKey) else { return }
        let legacyURL = URL.applicationSupportDirectory.appending(path: "default.store")
        guard FileManager.default.fileExists(atPath: legacyURL.path) else {
            defaults.set(true, forKey: legacyMigrationKey)
            return
        }
        // The unnamed default configuration opens default.store in Application Support.
        let legacyConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        guard let legacy = try? ModelContainer(for: schema, configurations: [legacyConfig]) else { return }
        let source = ModelContext(legacy)
        let target = ModelContext(container)
        do {
            for old in try source.fetch(FetchDescriptor<ClosetItem>()) {
                target.insert(copy(of: old))
            }
            for old in try source.fetch(FetchDescriptor<Inspiration>()) {
                let copy = Inspiration(imageData: old.imageData, title: old.title, tags: old.tagsRaw, note: old.note)
                copy.id = old.id
                copy.addedAt = old.addedAt
                target.insert(copy)
            }
            for old in try source.fetch(FetchDescriptor<Outfit>()) {
                let copy = Outfit(title: old.title, itemIDs: old.itemIDs, inspirationID: old.inspirationID, memo: old.memo)
                copy.id = old.id
                copy.createdAt = old.createdAt
                copy.wornDates = old.wornDates
                target.insert(copy)
            }
            for old in try source.fetch(FetchDescriptor<MaybeBuyItem>()) {
                let copy = MaybeBuyItem(name: old.name, category: old.category, colorName: old.colorName,
                                        price: old.price, note: old.note, imageData: old.imageData)
                copy.id = old.id
                copy.decisionRaw = old.decisionRaw
                copy.addedAt = old.addedAt
                target.insert(copy)
            }
            if let oldSettings = try source.fetch(FetchDescriptor<AppSettings>()).first,
               try target.fetch(FetchDescriptor<AppSettings>()).isEmpty {
                let settings = AppSettings()
                settings.hasOnboarded = oldSettings.hasOnboarded
                settings.ownerName = oldSettings.ownerName
                settings.declutterMonthsThreshold = oldSettings.declutterMonthsThreshold
                settings.lastDeclutterCheckAt = oldSettings.lastDeclutterCheckAt
                settings.notificationsEnabled = oldSettings.notificationsEnabled
                settings.notificationPermissionAsked = oldSettings.notificationPermissionAsked
                target.insert(settings)
            }
            try target.save()
            defaults.set(true, forKey: legacyMigrationKey)
        } catch {
            // Keep the legacy file untouched so a later launch can retry.
            target.rollback()
        }
    }

    private static func copy(of old: ClosetItem) -> ClosetItem {
        let item = ClosetItem(category: old.category, subLabel: old.subLabel, colorName: old.colorName,
                              colorHex: old.colorHex, brand: old.brand, memo: old.memo,
                              seasons: old.seasons, imageData: old.imageData, status: old.status)
        item.colorNamesRaw = old.colorNamesRaw
        item.id = old.id
        item.addedAt = old.addedAt
        item.lastUsedAt = old.lastUsedAt
        item.wearCount = old.wearCount
        return item
    }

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
        .onChange(of: scenePhase, initial: true) { _, phase in
            if revisit.shouldTrackOpen(on: phase) {
                AnalyticsManager.shared.trackAppOpened()
            }
        }
    }
}
