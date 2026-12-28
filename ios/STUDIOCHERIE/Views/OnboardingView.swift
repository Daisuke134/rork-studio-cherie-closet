//
//  OnboardingView.swift
//

import SwiftUI

struct OnboardingView: View {
    @Bindable var settings: AppSettings
    @State private var pageIndex: Int = 0
    @State private var nameInput: String = ""

    private let pages: [OnboardingPage] = [
        .init(
            kicker: "STUDIO CHERIE",
            title: "あなたの\n専属スタイリスト",
            subtitle: "まずはお気に入りの服を1着、写真で登録。\n無料で始められます。",
            symbol: "sparkles"
        ),
        .init(
            kicker: "CLOSET",
            title: "持ち物を\nまるごと記録",
            subtitle: "服・靴・小物を写真で登録。\nもう「何を持っているか」忘れません。",
            symbol: "tshirt"
        ),
        .init(
            kicker: "STYLING",
            title: "理想に近づく\nコーデを作る",
            subtitle: "なりたい人を保存して、\n手持ちの服で理想のスタイルへ。",
            symbol: "wand.and.stars"
        ),
        .init(
            kicker: "WISE BUYING",
            title: "買う前に、\n何度着回せるか。",
            subtitle: "迷ったらまず登録。\nクローゼットとの相性を可視化します。",
            symbol: "bag"
        ),
    ]

    var body: some View {
        ZStack {
            PaperBackground()
            VStack(spacing: 0) {
                if pageIndex < pages.count {
                    OnboardingPageView(page: pages[pageIndex])
                        .id(pageIndex)
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
                } else {
                    OnboardingNamePage(name: $nameInput)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }

                Spacer(minLength: 0)

                pageDots
                    .padding(.bottom, 16)

                Button(action: advance) {
                    Text(tr(buttonLabel))
                }
                .buttonStyle(InkButtonStyle())
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
            }
        }
        .onAppear {
            AnalyticsManager.shared.trackOnboardingStarted()
            AnalyticsManager.shared.trackScreenViewed(screenName: "onboarding_step_\(pageIndex + 1)")
        }
        .onChange(of: pageIndex) { _, newIndex in
            AnalyticsManager.shared.trackScreenViewed(screenName: "onboarding_step_\(newIndex + 1)")
        }
    }

    private var buttonLabel: String {
        if pageIndex < pages.count - 1 { return "つづける" }
        if pageIndex == pages.count - 1 { return "はじめる" }
        return "クローゼットを開く"
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<(pages.count + 1), id: \.self) { i in
                Capsule()
                    .fill(i == pageIndex ? Theme.ink : Theme.hairline)
                    .frame(width: i == pageIndex ? 22 : 6, height: 6)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: pageIndex)
            }
        }
    }

    private func advance() {
        let haptic = UIImpactFeedbackGenerator(style: .soft)
        haptic.impactOccurred()
        withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
            if pageIndex < pages.count {
                pageIndex += 1
            } else {
                settings.ownerName = nameInput.trimmingCharacters(in: .whitespaces)
                settings.hasOnboarded = true
                AnalyticsManager.shared.trackOnboardingCompleted()
                Task {
                    let granted = await NotificationService.requestPermission()
                    AnalyticsManager.shared.trackNotificationPermissionResult(
                        result: granted ? "granted" : "denied",
                        source: "onboarding"
                    )
                    settings.notificationPermissionAsked = true
                    settings.notificationsEnabled = granted
                }
            }
        }
    }
}

struct OnboardingPage {
    let kicker: String
    let title: String
    let subtitle: String
    let symbol: String
}

struct OnboardingPageView: View {
    let page: OnboardingPage
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer().frame(height: 40)
            // Editorial mark
            ZStack {
                Circle()
                    .strokeBorder(Theme.gold, lineWidth: 0.5)
                    .frame(width: 220, height: 220)
                Circle()
                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
                    .frame(width: 180, height: 180)
                Image(systemName: page.symbol)
                    .font(.system(size: 56, weight: .ultraLight))
                    .foregroundStyle(Theme.ink)
                    .scaleEffect(appeared ? 1 : 0.7)
                    .opacity(appeared ? 1 : 0)
            }
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Rectangle().fill(Theme.gold).frame(width: 22, height: 1)
                    Text(page.kicker)
                        .font(.serifEditorial(11, weight: .medium))
                        .tracking(5)
                        .foregroundStyle(Theme.gold)
                }
                Text(tr(page.title))
                    .font(.mincho(34, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(8)
                Text(tr(page.subtitle))
                    .font(.gothic(14))
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(6)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 16)
        }
        .padding(.horizontal, 32)
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.05)) {
                appeared = true
            }
        }
    }
}

struct OnboardingNamePage: View {
    @Binding var name: String
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Spacer().frame(height: 80)
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 22, height: 1)
                Text("WELCOME")
                    .font(.serifEditorial(11, weight: .medium))
                    .tracking(5)
                    .foregroundStyle(Theme.gold)
            }
            Text("お名前を\n教えてください")
                .font(.mincho(32, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineSpacing(6)
            Text("コーデ提案で呼びかけに使います。")
                .font(.gothic(13))
                .foregroundStyle(Theme.inkSoft)

            VStack(alignment: .leading, spacing: 6) {
                TextField("例：ちえ", text: $name)
                    .font(.mincho(22))
                    .foregroundStyle(Theme.ink)
                    .focused($focused)
                    .padding(.vertical, 12)
                Rectangle().fill(Theme.ink).frame(height: 1)
            }
            .padding(.top, 24)
        }
        .padding(.horizontal, 32)
        .onAppear { focused = true }
    }
}
