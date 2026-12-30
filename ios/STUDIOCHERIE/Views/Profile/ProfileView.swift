//
//  ProfileView.swift
//  Feature 6: 保管庫 + 断捨離アラート
//

import SwiftUI
import SwiftData

struct ProfileView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsList: [AppSettings]
    @Query private var allItems: [ClosetItem]
    @Query private var outfits: [Outfit]
    @Query private var inspirations: [Inspiration]

    @State private var declutterPrompt: ClosetItem?
    @State private var showThresholdSheet = false
    @State private var showSubscription = false
    @State private var showDiagnosis = false

    private var settings: AppSettings? { settingsList.first }
    private var ownerName: String { settings?.ownerName ?? "" }

    private var declutterCandidates: [ClosetItem] {
        allItems.filter(\.isDeclutterCandidate)
    }
    private var storedItems: [ClosetItem] { allItems.filter { $0.status == .stored } }
    private var declutterBox: [ClosetItem] { allItems.filter { $0.status == .decluttered } }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        profileHeader
                            .padding(.horizontal, 20)
                            .padding(.top, 12)

                        statsBlock
                            .padding(.horizontal, 20)

                        if !declutterCandidates.isEmpty {
                            SectionHeader(
                                title: tr("断捨離のお知らせ"),
                                subtitle: tr("2年以上着ていないアイテムがあります。")
                            )
                            VStack(spacing: 10) {
                                ForEach(declutterCandidates) { item in
                                    DeclutterAlertRow(item: item) {
                                        declutterPrompt = item
                                    }
                                    .padding(.horizontal, 20)
                                }
                            }
                        }

                        if !storedItems.isEmpty {
                            SectionHeader(
                                title: tr("保管庫"),
                                subtitle: tr("コーデ提案から外しているアイテム。")
                            )
                            boxStrip(items: storedItems, symbol: "archivebox")
                        }

                        // シェリーメソッド診断（骨格＋ベースカラー）#45
                        SectionHeader(
                            title: tr("シェリーメソッド診断"),
                            subtitle: tr("骨格とベースカラーから、似合う服の目安を。")
                        )
                        Button {
                            showDiagnosis = true
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("骨格・カラー診断をはじめる")
                                        .font(.mincho(15, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                    Text(tr("質問か写真から・約1分"))
                                        .font(.gothic(10))
                                        .foregroundStyle(Theme.inkMute)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.inkMute)
                            }
                            .padding(14)
                            .background(Theme.card)
                            .clipShape(.rect(cornerRadius: 4))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(Theme.gold.opacity(0.6), lineWidth: 0.5)
                            }
                        }
                        .accessibilityIdentifier("start-diagnosis")
                        .buttonStyle(.plain)
                        .padding(.horizontal, 20)

                        // Bye-Bye box entry (#1400)
                        SectionHeader(
                            title: "Bye-Bye Box",
                            subtitle: tr("手放した服を、写真と思い出で残す。")
                        )
                        byeByeLink

                        SectionHeader(title: tr("設定"))
                        settingsBlock
                            .padding(.horizontal, 20)
                        ClosetBackupControls()
                            .padding(.horizontal, 20)

                        Spacer().frame(height: 100)
                    }
                }
            }
        }
        .sheet(isPresented: $showSubscription) { ClosetSubscriptionView() }
        .sheet(isPresented: $showDiagnosis) { DiagnosisView() }
        .alert(item: $declutterPrompt) { item in
            Alert(
                title: Text("これは2年以上使用されていません"),
                message: Text(tr("「%@」をバイバイボックス（お別れしたい）に入れますか？", item.subLabel.isEmpty ? tr(item.category.rawValue) : item.subLabel)),
                primaryButton: .destructive(Text("バイバイボックスへ")) {
                    item.moveToByeByeBox(.wanting)
                    try? modelContext.save()
                },
                secondaryButton: .cancel(Text("もう少し置いておく")) {
                    // mark to suppress for a while - bump lastUsedAt to now to defer
                    item.lastUsedAt = Date()
                }
            )
        }
    }

    private func byeByeCount(_ state: ByeByeState) -> Int {
        declutterBox.filter { $0.byeByeState == state }.count
    }

    private var byeByeLink: some View {
        NavigationLink {
            ByeByeBoxView()
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "hands.and.sparkles")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(Theme.gold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("バイバイボックス")
                            .font(.mincho(15, weight: .bold))
                            .foregroundStyle(Theme.ink)
                        Text(declutterBox.isEmpty ? tr("まだ空です") : tr("%@点を記録中", String(declutterBox.count)))
                            .font(.gothic(10))
                            .foregroundStyle(Theme.inkMute)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.inkMute)
                }
                HStack(spacing: 0) {
                    ForEach(ByeByeState.allCases) { state in
                        VStack(spacing: 2) {
                            Text("\(byeByeCount(state))")
                                .font(.serifEditorial(18, weight: .light))
                                .foregroundStyle(Theme.ink)
                            Text(tr(state.shortLabel))
                                .font(.gothic(9))
                                .foregroundStyle(Theme.inkMute)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(16)
            .background(Theme.card)
            .clipShape(.rect(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Theme.gold.opacity(0.6), lineWidth: 0.5)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
    }

    private var profileHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 18, height: 1)
                Text("STUDIO CHERIE")
                    .font(.serifEditorial(11, weight: .medium))
                    .tracking(5)
                    .foregroundStyle(Theme.gold)
            }
            Text(ownerName.isEmpty ? tr("プロフィール") : tr("%@さんの\nスタイルログ", ownerName))
                .font(.mincho(28, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineSpacing(4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statsBlock: some View {
        HStack(spacing: 0) {
            statTile(value: allItems.count, label: tr("アイテム"))
            divider
            statTile(value: outfits.count, label: tr("コーデ"))
            divider
            statTile(value: inspirations.count, label: tr("理想"))
        }
        .padding(.vertical, 18)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline.opacity(0.6)).frame(width: 0.5, height: 36)
    }

    private func statTile(value: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.serifEditorial(28, weight: .light))
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.gothic(9))
                .tracking(2)
                .foregroundStyle(Theme.inkMute)
        }
        .frame(maxWidth: .infinity)
    }

    private func boxStrip(items: [ClosetItem], symbol: String) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Theme.card
                            .frame(width: 108, height: 144)
                            .overlay {
                                ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                            }
                            .overlay(alignment: .topLeading) {
                                Image(systemName: symbol)
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.paper)
                                    .padding(5)
                                    .background(Circle().fill(Theme.ink))
                                    .padding(6)
                            }
                            .clipShape(.rect(cornerRadius: 3))
                        Text(item.subLabel.isEmpty ? tr(item.category.rawValue) : item.subLabel)
                            .font(.mincho(11))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .frame(width: 110, alignment: .leading)
                    }
                }
            }
        }
        .contentMargins(.horizontal, 20)
    }

    private var settingsBlock: some View {
        VStack(spacing: 0) {
            Button { showThresholdSheet = true } label: {
                settingRowChevron(label: tr("断捨離アラート"), value: tr("%@ヶ月", String(settings?.declutterMonthsThreshold ?? 24)))
            }
            .buttonStyle(.plain)
            divider2
            Toggle(isOn: Binding(
                get: { settings?.notificationsEnabled ?? true },
                set: { newVal in
                    settings?.notificationsEnabled = newVal
                    if newVal {
                        Task {
                            let granted = await NotificationService.requestPermission()
                            AnalyticsManager.shared.trackNotificationPermissionResult(
                                result: granted ? "granted" : "denied",
                                source: "profile"
                            )
                            await NotificationService.refreshDeclutterReminders(
                                items: allItems,
                                thresholdMonths: settings?.declutterMonthsThreshold ?? 24
                            )
                        }
                    } else {
                        NotificationService.cancelAll()
                    }
                }
            )) {
                Text("通知でお知らせを受け取る")
                    .font(.mincho(13))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.ink)
            .padding(.vertical, 8)
            divider2
            settingRow(label: tr("アイテム数"), value: "\(allItems.count)")
            divider2
            Button { showSubscription = true } label: {
                settingRowChevron(label: ClosetRegistrationPolicy.everythingFree ? tr("ご利用プラン") : tr("月額プラン・購入を復元"), value: ClosetRegistrationPolicy.everythingFree ? "" : (subscription.hasSubscription ? tr("利用中") : tr("30点まで無料")))
            }
            .buttonStyle(.plain)
            divider2
            Button {
                if let s = settings {
                    s.hasOnboarded = false
                }
            } label: {
                HStack {
                    Text("オンボーディングをやり直す")
                        .font(.mincho(13))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.inkMute)
                }
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
        .sheet(isPresented: $showThresholdSheet) {
            if let s = settings {
                ThresholdEditSheet(settings: s, allItems: allItems)
                    .presentationDetents([.height(380)])
            }
        }
    }

    private func settingRowChevron(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.mincho(13))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(value)
                .font(.serifEditorial(13))
                .foregroundStyle(Theme.inkSoft)
            Image(systemName: "chevron.right")
                .font(.system(size: 11))
                .foregroundStyle(Theme.inkMute)
                .padding(.leading, 4)
        }
        .padding(.vertical, 14)
    }

    private var divider2: some View {
        Rectangle().fill(Theme.hairline.opacity(0.5)).frame(height: 0.5)
    }

    private func settingRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.mincho(13))
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(value)
                .font(.serifEditorial(13))
                .foregroundStyle(Theme.inkSoft)
        }
        .padding(.vertical, 14)
    }
}

struct ThresholdEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var settings: AppSettings
    let allItems: [ClosetItem]

    private let options = [6, 12, 18, 24, 36]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                Text("DECLUTTER")
                    .font(.serifEditorial(10, weight: .medium))
                    .tracking(4)
                    .foregroundStyle(Theme.gold)
            }
            Text("何ヶ月使わなかったら\nお知らせしますか？")
                .font(.mincho(22, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineSpacing(4)
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { months in
                    Button(tr("%@ヶ月", String(months))) {
                        settings.declutterMonthsThreshold = months
                        let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                    }
                    .buttonStyle(GoldChipStyle(selected: settings.declutterMonthsThreshold == months))
                }
            }
            Text("選んだ期間を超えて使われていないアイテムを、プロフィールと通知でお知らせします。")
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
                .lineSpacing(4)
            Spacer()
            Button {
                Task {
                    if settings.notificationsEnabled {
                        await NotificationService.refreshDeclutterReminders(
                            items: allItems,
                            thresholdMonths: settings.declutterMonthsThreshold
                        )
                    }
                }
                dismiss()
            } label: { Text("保存") }
                .buttonStyle(InkButtonStyle())
        }
        .padding(24)
        .background(Theme.paper)
    }
}

struct DeclutterAlertRow: View {
    let item: ClosetItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Theme.card
                    .frame(width: 60, height: 80)
                    .overlay { ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit) }
                    .clipShape(.rect(cornerRadius: 3))

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.subLabel.isEmpty ? tr(item.category.rawValue) : item.subLabel)
                        .font(.mincho(14, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(tr("%@ヶ月以上着ていません", String(item.monthsSinceLastUse ?? 0)))
                        .font(.gothic(10))
                        .foregroundStyle(Theme.rose)
                    Text("断捨離BOXに入れますか？")
                        .font(.gothic(10))
                        .foregroundStyle(Theme.inkMute)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(Theme.inkMute)
            }
            .padding(12)
            .background(Theme.card)
            .clipShape(.rect(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Theme.rose.opacity(0.4), lineWidth: 0.5)
            }
        }
        .buttonStyle(.plain)
    }
}
