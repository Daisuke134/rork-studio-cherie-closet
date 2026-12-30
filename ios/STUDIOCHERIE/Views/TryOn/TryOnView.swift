//
//  TryOnView.swift
//  Issue #1399 — 「買うか迷った服」を、自分の全身写真に重ねて見る。
//
//  Lives on SuggestView (feature 5 = 買う前の答え合わせ). Free for now;
//  pricing is an owner decision and is NOT decided here.
//

import SwiftUI
import SwiftData

struct TryOnView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var settingsList: [AppSettings]
    @State private var coordinator: TryOnCoordinator
    @State private var bodyPhoto: Data?
    @State private var garmentPhoto: Data?
    @State private var isPickingBody = false
    @State private var showConsent = false
    let item: MaybeBuyItem

    @MainActor
    init(item: MaybeBuyItem, configuration: TryOnConfiguration = .fromBundle()) {
        self.item = item
        _coordinator = State(initialValue: TryOnCoordinator(configuration: configuration))
        _garmentPhoto = State(initialValue: item.imageData)
    }

    private var settings: AppSettings? { settingsList.first }
    private var displayImage: Data? { coordinator.result ?? item.tryOnImageData }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if !coordinator.isAvailable { unavailableCard }
                        stage
                        bodyPhotoPicker
                        if (settings?.tryOnConsentVersion ?? 0) > 0 { revokeConsentButton }
                        if coordinator.isAvailable { generateButton }
                        if coordinator.isGenerating { progressRow }
                        if let message = coordinator.lastError?.errorDescription {
                            Text(message).font(.mincho(13)).foregroundStyle(Theme.rose)
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("試着して見る")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
            .task {
                if bodyPhoto == nil { bodyPhoto = settings?.tryOnBodyPhoto }
            }
            .sheet(isPresented: $showConsent) {
                TryOnConsentView(
                    onAccept: { grantConsent(); showConsent = false; Task { await run() } },
                    onCancel: { showConsent = false }
                )
            }
        }
    }

    private var stage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(Theme.card)
            if let displayImage {
                ItemImage(data: displayImage)
                    .clipShape(.rect(cornerRadius: 4))
                    .overlay(alignment: .bottom) {
                        Text("AIで生成した試着イメージです。実際の着用感とは異なります。")
                            .font(.gothic(10))
                            .foregroundStyle(Theme.inkMute)
                            .padding(8)
                    }
            } else if bodyPhoto != nil {
                HStack(spacing: 8) {
                    ItemImage(data: bodyPhoto)
                    Rectangle().fill(Theme.hairline).frame(width: 1)
                    ItemImage(data: garmentPhoto, fallbackSymbol: item.category.symbol)
                }
                .padding(10)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "person.crop.rectangle")
                        .font(.system(size: 30, weight: .ultraLight))
                    Text("全身写真と服の写真を用意してください")
                        .font(.gothic(12))
                }
                .foregroundStyle(Theme.inkMute)
            }
        }
        .frame(height: 380)
        .clipShape(.rect(cornerRadius: 4))
    }

    private var bodyPhotoPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("あなたの全身写真").font(.mincho(14, weight: .bold)).foregroundStyle(Theme.ink)
            Text("全身が写った写真を1枚。端末にだけ保存され、試着のときだけ送信されます。")
                .font(.gothic(11)).foregroundStyle(Theme.inkMute)
            PhotoPickerButton(imageData: $bodyPhoto, removesBackground: false, isProcessing: $isPickingBody) {
                Label(bodyPhoto == nil ? tr("全身写真を選ぶ") : tr("全身写真を変更"), systemImage: "photo")
                    .font(.gothic(12))
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(Theme.card)
                    .foregroundStyle(Theme.ink)
                    .clipShape(.rect(cornerRadius: 4))
            }
        }
    }

    private var generateButton: some View {
        Button {
            Task {
                if TryOnConsent.requiresConsent(grantedVersion: settings?.tryOnConsentVersion) {
                    showConsent = true
                } else {
                    await run()
                }
            }
        } label: {
            Text(coordinator.isGenerating ? tr("生成中…") : tr("試着画像をつくる"))
        }
        .buttonStyle(InkButtonStyle())
        .disabled(coordinator.isGenerating || bodyPhoto == nil || garmentPhoto == nil)
    }

    private var progressRow: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("試着画像をつくっています…（8秒ほど）")
                .font(.gothic(12)).foregroundStyle(Theme.inkSoft)
        }
    }

    private var unavailableCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("試着は準備中です").font(.mincho(15, weight: .bold)).foregroundStyle(Theme.ink)
            Text("この端末ではまだ試着を利用できません。次のアップデートでお知らせします。")
                .font(.gothic(11)).foregroundStyle(Theme.inkMute)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
    }

    private var revokeConsentButton: some View {
        Button(role: .destructive) {
            settings?.tryOnConsentVersion = 0
            settings?.tryOnBodyPhoto = nil
            bodyPhoto = nil
            coordinator.result = nil
        } label: {
            Text("同意を取り消して全身写真を消す")
                .font(.gothic(12))
                .foregroundStyle(Theme.rose)
        }
    }

    private func grantConsent() {
        settings?.tryOnConsentVersion = TryOnConsent.version
    }

    private func run() async {
        guard let settings else { return }
        guard let body = bodyPhoto else { coordinator.lastError = .missingBodyPhoto; return }
        guard let garment = garmentPhoto else { coordinator.lastError = .missingGarment; return }
        let used = TryOnUsage.usedToday(
            storedDay: settings.tryOnUsageDay,
            storedCount: settings.tryOnUsageCount
        )
        await coordinator.generate(
            personImage: body,
            garmentImage: garment,
            category: item.category,
            consentGrantedVersion: settings.tryOnConsentVersion,
            usedToday: used,
            onReset: {
                settings.tryOnUsageDay = TryOnUsage.todayKey()
                settings.tryOnUsageCount = used + 1
                settings.tryOnBodyPhoto = body
            }
        )
        if let result = coordinator.result {
            item.tryOnImageData = result
            AnalyticsManager.shared.track("tryon_generated", properties: [
                "category": item.category.rawValue,
                "free": true,
            ])
        }
    }
}

struct TryOnConsentView: View {
    var onAccept: () -> Void
    var onCancel: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(TryOnConsent.title).font(.mincho(20, weight: .bold)).foregroundStyle(Theme.ink)
                        Text(TryOnConsent.summary).font(.mincho(14)).foregroundStyle(Theme.inkSoft)
                        ForEach(TryOnConsent.points, id: \.self) { point in
                            HStack(alignment: .top, spacing: 8) {
                                Circle().fill(Theme.gold).frame(width: 5, height: 5).padding(.top, 6)
                                Text(point).font(.gothic(12)).foregroundStyle(Theme.inkSoft)
                            }
                        }
                    }
                    .padding(20)
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button(action: onAccept) { Text("同意して試着する") }.buttonStyle(InkButtonStyle())
                    Button(action: onCancel) { Text("あとで") }.buttonStyle(InkButtonStyle(filled: false))
                }
                .padding(20)
            }
        }
    }
}
