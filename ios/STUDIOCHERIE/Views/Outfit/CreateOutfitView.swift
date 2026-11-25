//
//  CreateOutfitView.swift
//

import SwiftUI
import SwiftData

struct CreateOutfitView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Query(sort: \ClosetItem.addedAt, order: .reverse) private var allItems: [ClosetItem]
    @Query private var settingsList: [AppSettings]

    var targetInspiration: Inspiration? = nil

    @State private var title: String = ""
    @State private var memo: String = ""
    @State private var selectedIDs: Set<UUID> = []
    @State private var categoryFilter: ItemCategory? = nil

    private var available: [ClosetItem] {
        allItems.filter { $0.status == .active }
            .filter { categoryFilter == nil || $0.category == categoryFilter }
    }

    private var selectedItems: [ClosetItem] {
        allItems.filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let target = targetInspiration {
                            HStack(spacing: 12) {
                                Color(.secondarySystemBackground)
                                    .frame(width: 60, height: 80)
                                    .overlay { ItemImage(data: target.imageData) }
                                    .clipShape(.rect(cornerRadius: 3))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("理想に近づける")
                                        .font(.serifEditorial(10, weight: .medium))
                                        .tracking(3)
                                        .foregroundStyle(Theme.gold)
                                    Text(target.title.isEmpty ? "理想のコーデ" : target.title)
                                        .font(.mincho(14, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(Theme.card)
                            .clipShape(.rect(cornerRadius: 4))
                        }

                        FormSectionHeader(title: "コーデ名")
                        TextField("例：休日のきれいめカジュアル", text: $title)
                            .font(.mincho(15))
                            .padding(.vertical, 8)
                            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }

                        // Selected preview
                        if !selectedItems.isEmpty {
                            FormSectionHeader(title: "選択中（\(selectedItems.count)）")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(selectedItems) { item in
                                        Color(.secondarySystemBackground)
                                            .frame(width: 80, height: 100)
                                            .overlay {
                                                ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol)
                                            }
                                            .overlay(alignment: .topTrailing) {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.system(size: 18))
                                                    .foregroundStyle(Theme.ink)
                                                    .background(Circle().fill(Theme.paper))
                                                    .padding(4)
                                            }
                                            .clipShape(.rect(cornerRadius: 3))
                                            .onTapGesture { selectedIDs.remove(item.id) }
                                    }
                                }
                            }
                            .contentMargins(.horizontal, 0)
                        }

                        FormSectionHeader(title: "クローゼットから選ぶ")

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button("すべて") { categoryFilter = nil }
                                    .buttonStyle(GoldChipStyle(selected: categoryFilter == nil))
                                ForEach(ItemCategory.allCases) { c in
                                    Button(c.rawValue) { categoryFilter = c }
                                        .buttonStyle(GoldChipStyle(selected: categoryFilter == c))
                                }
                            }
                        }
                        .contentMargins(.horizontal, 0)

                        if available.isEmpty {
                            Text("該当するアイテムがありません。")
                                .font(.gothic(12))
                                .foregroundStyle(Theme.inkMute)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 40)
                        } else {
                            LazyVGrid(columns: [
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8),
                            ], spacing: 8) {
                                ForEach(available) { item in
                                    let chosen = selectedIDs.contains(item.id)
                                    Color(.secondarySystemBackground)
                                        .frame(height: 110)
                                        .overlay {
                                            ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol)
                                        }
                                        .overlay {
                                            if chosen {
                                                Theme.ink.opacity(0.35)
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 22))
                                                    .foregroundStyle(Theme.paper)
                                            }
                                        }
                                        .clipShape(.rect(cornerRadius: 3))
                                        .onTapGesture {
                                            let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                                            if chosen { selectedIDs.remove(item.id) }
                                            else { selectedIDs.insert(item.id) }
                                        }
                                }
                            }
                        }

                        FormSectionHeader(title: "メモ")
                        TextField("シーン、感想など", text: $memo, axis: .vertical)
                            .font(.mincho(14))
                            .lineLimit(3...6)
                            .padding(.vertical, 8)
                            .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }

                        Button { save() } label: { Text("コーデを保存") }
                            .buttonStyle(InkButtonStyle())
                            .disabled(selectedIDs.isEmpty)
                            .opacity(selectedIDs.isEmpty ? 0.4 : 1)
                            .padding(.top, 8)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("コーデを組む")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private func save() {
        let outfit = Outfit(
            title: title,
            itemIDs: Array(selectedIDs),
            inspirationID: targetInspiration?.id,
            memo: memo
        )
        modelContext.insert(outfit)
        let h = UINotificationFeedbackGenerator(); h.notificationOccurred(.success)
        // AdMob: natural break after a completed save (frequency-capped in AdPolicy).
        AdManager.shared.outfitSaveCompleted(
            hasSubscription: subscription.hasSubscription,
            hasOnboarded: settingsList.first?.hasOnboarded ?? false
        )
        dismiss()
    }
}

struct OutfitDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var outfit: Outfit
    @Query private var allItems: [ClosetItem]
    @Query private var inspirations: [Inspiration]

    private var resolved: [ClosetItem] {
        outfit.itemIDs.compactMap { id in allItems.first { $0.id == id } }
    }
    private var inspo: Inspiration? {
        guard let id = outfit.inspirationID else { return nil }
        return inspirations.first { $0.id == id }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if let inspo {
                            HStack(spacing: 12) {
                                Color(.secondarySystemBackground)
                                    .frame(width: 60, height: 80)
                                    .overlay { ItemImage(data: inspo.imageData) }
                                    .clipShape(.rect(cornerRadius: 3))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("INSPIRED BY")
                                        .font(.serifEditorial(10, weight: .medium))
                                        .tracking(3)
                                        .foregroundStyle(Theme.gold)
                                    Text(inspo.title.isEmpty ? "理想" : inspo.title)
                                        .font(.mincho(13, weight: .bold))
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(Theme.card)
                            .clipShape(.rect(cornerRadius: 4))
                        }

                        Text(outfit.title.isEmpty ? "無題のコーデ" : outfit.title)
                            .font(.mincho(26, weight: .bold))

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8),
                        ], spacing: 8) {
                            ForEach(resolved) { item in
                                VStack(alignment: .leading, spacing: 4) {
                                    Color(.secondarySystemBackground)
                                        .frame(height: 180)
                                        .overlay {
                                            ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol)
                                        }
                                        .clipShape(.rect(cornerRadius: 3))
                                    Text(item.subLabel.isEmpty ? item.category.rawValue : item.subLabel)
                                        .font(.mincho(11, weight: .bold))
                                        .lineLimit(1)
                                }
                            }
                        }

                        if !outfit.memo.isEmpty {
                            Text(outfit.memo)
                                .font(.mincho(13))
                                .foregroundStyle(Theme.inkSoft)
                        }

                        Button {
                            outfit.wornDates.append(Date())
                            for item in resolved {
                                item.wearCount += 1
                                item.lastUsedAt = Date()
                            }
                            let h = UINotificationFeedbackGenerator(); h.notificationOccurred(.success)
                        } label: {
                            Text("今日このコーデを着た")
                        }
                        .buttonStyle(InkButtonStyle())

                        if !outfit.wornDates.isEmpty {
                            Text("着用回数：\(outfit.wornDates.count)")
                                .font(.gothic(11))
                                .foregroundStyle(Theme.gold)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }

                        Button(role: .destructive) {
                            modelContext.delete(outfit)
                            dismiss()
                        } label: {
                            Text("コーデを削除")
                                .font(.gothic(12))
                                .foregroundStyle(Theme.rose)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 6)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
        }
    }
}
