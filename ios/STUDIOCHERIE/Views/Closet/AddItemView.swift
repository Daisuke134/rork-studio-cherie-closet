//
//  AddItemView.swift
//

import SwiftUI
import SwiftData

struct AddItemView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Query private var registeredItems: [ClosetItem]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var imageData: Data?
    @State private var isProcessingPhoto = false
    @State private var isAutoTagging = false
    @State private var autoTagNote: String?
    @State private var autoTagRequest = UUID()
    @State private var showSubscription = false
    @State private var showSaveError = false
    @State private var category: ItemCategory?
    @State private var categoryEditCount = 0
    @State private var colorEditCount = 0
    @State private var categoryWasAutoFilled = false
    @State private var colorsWereAutoFilled = false
    @State private var subLabel: String = ""
    @State private var brand: String = ""
    @State private var colorName: String = ""
    @State private var colorHex: String = "#1F1A17"
    @State private var colorNames: [String] = []
    @State private var memo: String = ""
    @State private var seasons: Set<ItemSeason> = []
    @State private var byeByeMatch: ByeByeEngine.Match?

    private let palette: [(String, String)] = [
        ("ホワイト", "#F5F1EA"),
        ("ベージュ", "#D8C7AB"),
        ("グレー", "#9C9892"),
        ("ブラック", "#1F1A17"),
        ("ネイビー", "#2A3450"),
        ("ブラウン", "#6B4F33"),
        ("カーキ", "#7A7A4F"),
        ("レッド", "#9E3A35"),
        ("ピンク", "#D8A8A0"),
        ("ブルー", "#5C7B9C"),
        ("グリーン", "#5F7A55"),
        ("イエロー", "#D9B760"),
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(spacing: 24) {
                        photoSection
                        autoTagStatus
                        formSection
                        if registeredItems.isEmpty {
                            Text("下の「クローゼットに登録」を押すと、この服が保存されます。\n\niCloudで同期していない方は、機種変更やアプリの削除前に、プロフィールの「アイテムを保存する」で最新の服と写真をファイルに保存してください。")
                                .font(.gothic(13))
                                .foregroundStyle(Theme.ink)
                                .multilineTextAlignment(.center)
                                .padding(12)
                                .frame(maxWidth: .infinity)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
                                .accessibilityIdentifier("first-save-note")
                        }
                    }
                    .padding(20)
                }
            }
            .safeAreaInset(edge: .bottom) { saveBar }
            .navigationTitle("新しいアイテム")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .sheet(isPresented: $showSubscription) { ClosetSubscriptionView() }
        .alert("服を登録できませんでした", isPresented: $showSaveError) {
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("入力内容はこの画面に残っています。もう一度お試しください。")
        }
        .sheet(item: $byeByeMatch) { match in
            ByeByeAlarmSheet(
                match: match,
                onProceed: {
                    byeByeMatch = nil
                    insertItem()
                },
                onCancel: { byeByeMatch = nil }
            )
        }
        .onChange(of: imageData) { _, newValue in
            guard let newValue else { return }
            runAutoTag(on: newValue)
        }
    }

    private var photoSection: some View {
        GarmentPhotoField(imageData: $imageData, isProcessing: $isProcessingPhoto)
    }

    private var formSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            FormSectionHeader(title: tr("カテゴリー"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ItemCategory.allCases) { c in
                        Button(tr(c.rawValue)) {
                            if category == nil { autoTagNote = nil }
                            category = c
                            categoryEditCount += 1
                            categoryWasAutoFilled = false
                        }
                            .buttonStyle(GoldChipStyle(selected: category == c))
                    }
                }
            }
            .contentMargins(.horizontal, 0)

            FormSectionHeader(title: tr("アイテム名"))
            inkField(text: $subLabel, placeholder: tr("例：白ブラウス"))

            FormSectionHeader(title: tr("ブランド"))
            inkField(text: $brand, placeholder: tr("任意"))

            FormSectionHeader(title: tr("カラー(複数選べます)"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(palette, id: \.0) { name, hex in
                        Button {
                            toggleColor(name)
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 30, height: 30)
                                    .overlay {
                                        Circle().strokeBorder(
                                            colorNames.contains(name) ? Theme.ink : Theme.hairline,
                                            lineWidth: colorNames.contains(name) ? 1.5 : 0.5
                                        )
                                    }
                                Text(tr(name))
                                    .font(.gothic(9))
                                    .foregroundStyle(colorNames.contains(name) ? Theme.ink : Theme.inkMute)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .contentMargins(.horizontal, 0)

            FormSectionHeader(title: tr("シーズン"))
            HStack(spacing: 8) {
                ForEach(ItemSeason.allCases) { s in
                    Button(tr(s.rawValue)) {
                        if seasons.contains(s) { seasons.remove(s) } else { seasons.insert(s) }
                    }
                    .buttonStyle(GoldChipStyle(selected: seasons.contains(s)))
                }
            }

            FormSectionHeader(title: tr("メモ"))
            inkField(text: $memo, placeholder: tr("サイズ、購入日など"))
        }
    }

    private func inkField(text: Binding<String>, placeholder: String) -> some View {
        VStack(spacing: 4) {
            TextField(placeholder, text: text)
                .font(.mincho(15))
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 8)
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
        }
    }

    /// Multi-select colours (#1786). The first pick stays the primary colour
    /// (`colorName`/`colorHex`) so Bye-Bye matching and backups keep working.
    private func toggleColor(_ name: String) {
        if let i = colorNames.firstIndex(of: name) { colorNames.remove(at: i) } else { colorNames.append(name) }
        colorName = colorNames.first ?? ""
        colorHex = colorNames.first.flatMap { n in palette.first { $0.0 == n }?.1 } ?? "#1F1A17"
        colorEditCount += 1
        colorsWereAutoFilled = false
    }

    private var registrationCategory: ItemCategory? {
        guard !isProcessingPhoto, !isAutoTagging else { return nil }
        return GarmentAutoTagger.registrationCategory(category, hasPhoto: imageData != nil)
    }

    private func save() {
        guard let category = registrationCategory else { return }
        guard ClosetRegistrationPolicy.allowsRegistration(itemCount: registeredItems.count,
                                                         hasSubscription: subscription.hasSubscription) else {
            showSubscription = true
            return
        }
        if byeByeMatch == nil {
            if let match = ByeByeEngine.bestMatch(candidateCategory: category,
                                                  candidateColor: colorName,
                                                  candidateName: subLabel,
                                                  in: registeredItems) {
                byeByeMatch = match
                return
            }
        }
        insertItem()
    }

    private func insertItem() {
        guard let category = registrationCategory else { return }
        let item = ClosetItem(
            category: category,
            subLabel: subLabel,
            colorName: colorName,
            colorHex: colorHex,
            brand: brand,
            memo: memo,
            seasons: Array(seasons),
            imageData: imageData
        )
        item.colorNames = colorNames
        modelContext.insert(item)
        do {
            try modelContext.save()
        } catch {
            modelContext.delete(item)
            showSaveError = true
            return
        }
        let h = UINotificationFeedbackGenerator()
        h.notificationOccurred(.success)
        dismiss()
    }

    @ViewBuilder
    private var autoTagStatus: some View {
        if isAutoTagging {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(Theme.ink)
                Text(tr("写真から、服の種類と色を調べています…"))
                    .font(.gothic(12))
                    .foregroundStyle(Theme.inkSoft)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityIdentifier("auto-tag-progress")
        } else if let autoTagNote {
            Text(autoTagNote)
                .font(.gothic(12))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.vertical, 8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
                .accessibilityIdentifier("auto-tag-note")
        }
    }

    private var saveBar: some View {
        Button {
            save()
        } label: {
            Text("クローゼットに登録")
        }
        .buttonStyle(InkButtonStyle())
        .disabled(registrationCategory == nil)
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(Theme.paper)
    }

    private func runAutoTag(on data: Data) {
        let request = UUID()
        autoTagRequest = request
        autoTagNote = nil
        if categoryWasAutoFilled {
            category = nil
            categoryWasAutoFilled = false
        }
        if colorsWereAutoFilled {
            colorNames = []
            colorName = ""
            colorHex = "#1F1A17"
            colorsWereAutoFilled = false
        }
        let was = GarmentAutoTagSelection(
            category: category,
            colorNames: colorNames,
            categoryEditCount: categoryEditCount,
            colorEditCount: colorEditCount
        )
        isAutoTagging = true
        Task {
            let tag = await Task.detached(priority: .userInitiated) {
                GarmentAutoTagger.tag(imageData: data)
            }.value
            guard autoTagRequest == request else { return }
            isAutoTagging = false
            apply(tag, baseline: was)
        }
    }

    private func apply(_ tag: GarmentTag?, baseline was: GarmentAutoTagSelection) {
        let current = GarmentAutoTagSelection(
            category: category,
            colorNames: colorNames,
            categoryEditCount: categoryEditCount,
            colorEditCount: colorEditCount
        )
        let result = GarmentAutoTagger.apply(
            tag,
            to: current,
            baseline: was,
            availableColors: Set(palette.map(\.0))
        )
        if let appliedCategory = result.appliedCategory {
            category = appliedCategory
            categoryWasAutoFilled = true
        }
        if !result.appliedColorNames.isEmpty {
            colorNames = result.appliedColorNames
            colorName = result.appliedColorNames[0]
            colorHex = palette.first { $0.0 == result.appliedColorNames[0] }?.1 ?? colorHex
            colorsWereAutoFilled = true
        }
        autoTagNote = result.note
    }
}

struct FormSectionHeader: View {
    let title: String
    var body: some View {
        HStack(spacing: 6) {
            Rectangle().fill(Theme.gold).frame(width: 12, height: 1)
            Text(title)
                .font(.serifEditorial(10, weight: .medium))
                .tracking(3)
                .foregroundStyle(Theme.gold)
        }
    }
}
