//
//  RootTabView.swift
//

import SwiftUI
import SwiftData

struct RootTabView: View {
    @State private var selection: Tab = .closet
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Query private var allItems: [ClosetItem]

    enum Tab: Hashable {
        case closet, inspiration, outfit, suggest, profile
    }

    private var declutterCount: Int {
        allItems.filter(\.isDeclutterCandidate).count
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selection {
                case .closet: ClosetView()
                case .inspiration: InspirationView()
                case .outfit: OutfitsView()
                case .suggest: SuggestView()
                case .profile: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 0) {
                // AdMob banner: Inspiration (browsing) tab only, free users only.
                // Core flows (closet / suggest / outfit / profile) get no banner.
                if selection == .inspiration && !subscription.hasSubscription {
                    AdBannerView()
                        .frame(height: 50)
                        .background(Theme.paperDeep.opacity(0.85))
                }
                CustomTabBar(selection: $selection, declutterCount: declutterCount)
            }
        }
        .background(PaperBackground())
        .onAppear {
            AnalyticsManager.shared.trackScreenViewed(screenName: Self.screenName(for: selection))
        }
        .onChange(of: selection) { _, newSelection in
            AnalyticsManager.shared.trackScreenViewed(screenName: Self.screenName(for: newSelection))
        }
    }

    private static func screenName(for tab: Tab) -> String {
        switch tab {
        case .closet: return "closet"
        case .inspiration: return "inspiration"
        case .outfit: return "outfits"
        case .suggest: return "suggest"
        case .profile: return "profile"
        }
    }
}

struct CustomTabBar: View {
    @Binding var selection: RootTabView.Tab
    let declutterCount: Int

    private let items: [(RootTabView.Tab, String, String)] = [
        (.closet, "クローゼット", "square.grid.2x2"),
        (.inspiration, "理想", "heart"),
        (.outfit, "コーデ", "sparkles"),
        (.suggest, "提案", "lightbulb"),
        (.profile, "プロフィール", "person"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { tab, label, symbol in
                Button {
                    let h = UISelectionFeedbackGenerator()
                    h.selectionChanged()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        selection = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: symbol)
                                .font(.system(size: 18, weight: selection == tab ? .semibold : .regular))
                                .foregroundStyle(selection == tab ? Theme.ink : Theme.inkMute)
                            if tab == .profile && declutterCount > 0 {
                                Circle()
                                    .fill(Theme.rose)
                                    .frame(width: 6, height: 6)
                                    .offset(x: 6, y: -2)
                            }
                        }
                        Text(label)
                            .font(.gothic(9, weight: selection == tab ? .semibold : .regular))
                            .foregroundStyle(selection == tab ? Theme.ink : Theme.inkMute)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 28)
        .background(
            ZStack(alignment: .top) {
                Theme.paperDeep.opacity(0.85)
                    .background(.ultraThinMaterial)
                Rectangle().fill(Theme.hairline).frame(height: 0.5)
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
}
