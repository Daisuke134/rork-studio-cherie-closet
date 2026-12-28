//
//  ClosetView.swift
//  Feature 1: クローゼット — 服・靴・小物すべて登録
//

import SwiftUI
import SwiftData

struct ClosetView: View {
    @Environment(ClosetSubscriptionStore.self) private var subscription
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ClosetItem.addedAt, order: .reverse) private var items: [ClosetItem]
    @Query private var settingsList: [AppSettings]

    @State private var selectedCategory: ItemCategory? = nil
    @State private var statusFilter: ItemStatus = .active
    @State private var showAdd = false
    @State private var showSubscription = false
    @State private var detail: ClosetItem?
    @State private var showStored = false

    private var filtered: [ClosetItem] {
        items.filter { item in
            item.status == statusFilter &&
            (selectedCategory == nil || item.category == selectedCategory)
        }
    }

    private var ownerName: String {
        settingsList.first?.ownerName ?? ""
    }

    var body: some View {
        ZStack {
            PaperBackground()

            ScrollView {
                LazyVStack(spacing: 24, pinnedViews: []) {
                    header
                        .padding(.top, 12)
                        .padding(.horizontal, 20)

                    statusSegment
                        .padding(.horizontal, 20)

                    categoryStrip

                    if filtered.isEmpty {
                        emptyState
                            .padding(.top, 40)
                            .padding(.horizontal, 20)
                    } else {
                        grid
                            .padding(.horizontal, 16)
                    }

                    Spacer().frame(height: 100)
                }
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        let h = UIImpactFeedbackGenerator(style: .medium)
                        h.impactOccurred()
                        if ClosetRegistrationPolicy.allowsRegistration(itemCount: items.count, hasSubscription: subscription.hasSubscription) {
                            showAdd = true
                        } else {
                            showSubscription = true
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Theme.paper)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Theme.ink))
                            .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)
                    }
                    .accessibilityLabel("服を追加")
                    .padding(.trailing, 22)
                    .padding(.bottom, 100)
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddItemView()
        }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if subscription.hasSubscription { showAdd = true }
        }) {
            ClosetSubscriptionView()
        }
        .sheet(item: $detail) { item in
            ItemDetailView(item: item)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            EditorialHeader(
                kicker: "MY CLOSET",
                title: tr("クローゼット"),
                subtitle: ownerName.isEmpty ? tr("持ち物を、すべて。") : tr("%@さんの、すべて。", ownerName)
            )
            HStack(spacing: 14) {
                StatBlock(value: items.filter { $0.status == .active }.count, label: tr("アクティブ"))
                Rectangle().fill(Theme.hairline).frame(width: 0.5, height: 22)
                StatBlock(value: items.filter { $0.status == .stored }.count, label: tr("保管庫"))
                Rectangle().fill(Theme.hairline).frame(width: 0.5, height: 22)
                StatBlock(value: items.filter { $0.status == .decluttered }.count, label: tr("断捨離"))
            }
            .padding(.top, 14)
            Text(ClosetRegistrationPolicy.everythingFree
                 ? tr("登録 %@点", String(items.count))
                 : (subscription.hasSubscription
                    ? tr("登録 %@点 · 月額プラン利用中", String(items.count))
                    : tr("登録 %@点 · 30点まで無料、31点目から月額プラン", String(items.count))))
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
                .padding(.top, 8)
        }
    }

    private var statusSegment: some View {
        HStack(spacing: 0) {
            ForEach(ItemStatus.allCases, id: \.self) { status in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        statusFilter = status
                    }
                } label: {
                    VStack(spacing: 6) {
                        Text(tr(status.rawValue))
                            .font(.gothic(12, weight: statusFilter == status ? .semibold : .regular))
                            .foregroundStyle(statusFilter == status ? Theme.ink : Theme.inkMute)
                        Rectangle()
                            .fill(statusFilter == status ? Theme.ink : Color.clear)
                            .frame(height: 1)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
        }
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button("すべて") {
                    withAnimation { selectedCategory = nil }
                }
                .buttonStyle(GoldChipStyle(selected: selectedCategory == nil))

                ForEach(ItemCategory.allCases) { cat in
                    Button(tr(cat.rawValue)) {
                        withAnimation { selectedCategory = cat }
                    }
                    .buttonStyle(GoldChipStyle(selected: selectedCategory == cat))
                }
            }
        }
        .contentMargins(.horizontal, 20)
    }

    private var grid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
        ], spacing: 14) {
            ForEach(filtered) { item in
                ClosetItemCard(item: item)
                    .onTapGesture {
                        detail = item
                    }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray")
                .font(.system(size: 48, weight: .ultraLight))
                .foregroundStyle(Theme.inkMute)
            Text(statusFilter == .active ? tr("まずは1着、登録してみましょう。") : tr("ここには何もありません。"))
                .font(.mincho(16))
                .foregroundStyle(Theme.inkSoft)
            Text(statusFilter == .active ? tr("右下の＋ボタンから、お気に入りの一着を。") : tr("アイテム詳細から、ここへ移動できます。"))
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

struct StatBlock: View {
    let value: Int
    let label: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value)")
                .font(.serifEditorial(22, weight: .light))
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.gothic(9))
                .tracking(2)
                .foregroundStyle(Theme.inkMute)
        }
    }
}

struct ClosetItemCard: View {
    let item: ClosetItem

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            (item.imageData == nil ? Theme.card : Color.white)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay {
                    ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                }
                .overlay(alignment: .topTrailing) {
                    if item.wearCount > 0 {
                        Text(tr("%@回", String(item.wearCount)))
                            .font(.serifEditorial(10, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.paper.opacity(0.9))
                            .clipShape(Capsule())
                            .padding(8)
                    }
                }
                .clipShape(.rect(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.subLabel.isEmpty ? tr(item.category.rawValue) : item.subLabel)
                    .font(.mincho(13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text([item.brand, item.colorNames.map { tr($0) }.joined(separator: tr("・"))].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 4)
        }
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }
}

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        var v: UInt64 = 0
        Scanner(string: s).scanHexInt64(&v)
        let r, g, b: Double
        if s.count == 6 {
            r = Double((v >> 16) & 0xff) / 255
            g = Double((v >> 8) & 0xff) / 255
            b = Double(v & 0xff) / 255
        } else {
            r = 0; g = 0; b = 0
        }
        self = Color(red: r, green: g, blue: b)
    }
}
