//
//  ItemDetailView.swift
//

import SwiftUI
import SwiftData

struct ItemDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: ClosetItem
    @State private var showEdit = false
    @State private var showByeByeEntry = false
    @State private var showMercari = false

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(spacing: 20) {
                        (item.imageData == nil ? Theme.card : Color.white)
                            .aspectRatio(3.0 / 4.0, contentMode: .fit)
                            .frame(maxWidth: 345)
                            .overlay {
                                ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                            }
                            .clipShape(.rect(cornerRadius: 4))

                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 6) {
                                Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                                Text(item.category.rawValue.uppercased())
                                    .font(.serifEditorial(10, weight: .medium))
                                    .tracking(4)
                                    .foregroundStyle(Theme.gold)
                            }
                            Text(item.subLabel.isEmpty ? item.category.rawValue : item.subLabel)
                                .font(.mincho(26, weight: .bold))
                                .foregroundStyle(Theme.ink)

                            if !item.colorNames.isEmpty {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), alignment: .leading)], alignment: .leading) {
                                    ForEach(item.colorNames, id: \.self) { name in
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(Color(hex: ClosetItem.paletteHex[name] ?? item.colorHex))
                                                .frame(width: 12, height: 12)
                                                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 0.5))
                                            Text(name).font(.footnote).foregroundStyle(Theme.inkSoft)
                                        }
                                    }
                                }
                            }
                            if !item.brand.isEmpty {
                                Text(item.brand).font(.footnote).foregroundStyle(Theme.inkSoft)
                            }

                            if !item.seasons.isEmpty {
                                HStack(spacing: 6) {
                                    ForEach(item.seasons) { s in
                                        Text(s.rawValue)
                                            .font(.gothic(10))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Theme.paper)
                                            .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.5))
                                            .clipShape(Capsule())
                                            .foregroundStyle(Theme.inkSoft)
                                    }
                                }
                            }

                            if !item.memo.isEmpty {
                                Text(item.memo)
                                    .font(.mincho(13))
                                    .foregroundStyle(Theme.inkSoft)
                                    .padding(.top, 4)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        // Wear stats
                        HStack(spacing: 12) {
                            wearCard
                            statCard(
                                value: item.lastUsedAt.map(formatDate) ?? "—",
                                label: "前回着用",
                                small: true
                            )
                        }

                        // Storage actions
                        VStack(spacing: 10) {
                            statusButton(.active, label: "アクティブに戻す")
                            statusButton(.stored, label: "保管庫に入れる", subtitle: "コーデの選択肢から外しますが、データは残ります")
                        }
                        .padding(.top, 6)

                        // Bye-Bye box (#1400)
                        if item.isInByeByeBox {
                            byeByeSummary
                        } else {
                            Button {
                                showByeByeEntry = true
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("バイバイボックスへ")
                                            .font(.mincho(14, weight: .bold))
                                            .foregroundStyle(Theme.ink)
                                        Text("手放す品を、写真と思い出で残す")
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
                            .buttonStyle(.plain)
                        }

                        Button {
                            showMercari = true
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("メルカリに出す")
                                        .font(.mincho(14, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                    Text("出品文と価格の目安を自動で作ります")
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
                        .buttonStyle(.plain)

                        Button(role: .destructive) {
                            modelContext.delete(item)
                            dismiss()
                        } label: {
                            Text("完全に削除")
                                .font(.gothic(12))
                                .foregroundStyle(Theme.rose)
                        }
                        .padding(.top, 12)
                    }
                    .padding(20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                        .foregroundStyle(Theme.ink)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        showEdit = true
                    } label: {
                        Label("編集", systemImage: "pencil")
                            .font(.gothic(12, weight: .semibold))
                    }
                    .foregroundStyle(Theme.ink)
                    Button {
                        item.wearCount += 1
                        item.lastUsedAt = Date()
                        let h = UIImpactFeedbackGenerator(style: .soft)
                        h.impactOccurred()
                    } label: {
                        Label("着た", systemImage: "checkmark.seal")
                            .font(.gothic(12, weight: .semibold))
                    }
                    .foregroundStyle(Theme.gold)
                }
            }
            .sheet(isPresented: $showEdit) {
                EditItemView(item: item)
            }
            .sheet(isPresented: $showByeByeEntry) {
                ByeByeEntrySheet(item: item)
            }
            .sheet(isPresented: $showMercari) {
                MercariListingView(item: item)
            }
        }
    }

    @ViewBuilder
    private var byeByeSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: item.byeByeState.symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.gold)
                Text("バイバイボックス: \(item.byeByeState.label)")
                    .font(.mincho(13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            if let at = item.byeByeAt {
                Text("お別れした日: \(formatDate(at))")
                    .font(.gothic(10))
                    .foregroundStyle(Theme.inkMute)
            }
            if !item.byeByeNote.isEmpty {
                Text(item.byeByeNote)
                    .font(.gothic(11))
                    .foregroundStyle(Theme.inkSoft)
            }
            if let memory = item.byeByeMemoryPhotoData {
                Color(.secondarySystemBackground)
                    .frame(height: 180)
                    .overlay { ItemImage(data: memory, contentMode: .fit).padding(8) }
                    .clipShape(.rect(cornerRadius: 4))
            }
            Button {
                item.restoreFromByeByeBox()
                try? modelContext.save()
            } label: {
                Text("クローゼットに戻す")
            }
            .buttonStyle(InkButtonStyle(filled: false))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.gold.opacity(0.6), lineWidth: 0.5)
        }
    }

    private func statCard(value: String, label: String, small: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(small ? .mincho(15, weight: .bold) : .serifEditorial(28, weight: .light))
                .foregroundStyle(Theme.ink)
            Text(label)
                .font(.gothic(9))
                .tracking(2)
                .foregroundStyle(Theme.inkMute)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }

    private var wearCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Text("\(item.wearCount)")
                    .font(.serifEditorial(28, weight: .light))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button {
                    adjustWear(-1)
                } label: {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 18))
                        .foregroundStyle(item.wearCount > 0 ? Theme.ink : Theme.hairline)
                }
                .buttonStyle(.plain)
                .disabled(item.wearCount <= 0)
                Button {
                    adjustWear(+1)
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.ink)
                }
                .buttonStyle(.plain)
            }
            Text("着用回数")
                .font(.gothic(9))
                .tracking(2)
                .foregroundStyle(Theme.inkMute)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }

    private func adjustWear(_ delta: Int) {
        item.wearCount = max(0, item.wearCount + delta)
        if delta > 0 {
            item.lastUsedAt = Date()
        } else if item.wearCount == 0 {
            item.lastUsedAt = nil
        }
        let h = UIImpactFeedbackGenerator(style: .soft)
        h.impactOccurred()
    }

    private func statusButton(_ s: ItemStatus, label: String, subtitle: String? = nil) -> some View {
        let isCurrent = item.status == s
        return Button {
            withAnimation { item.status = s }
            let h = UIImpactFeedbackGenerator(style: .soft)
            h.impactOccurred()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.mincho(14, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(.gothic(10))
                            .foregroundStyle(Theme.inkMute)
                    }
                }
                Spacer()
                Image(systemName: isCurrent ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isCurrent ? Theme.ink : Theme.hairline)
            }
            .padding(14)
            .background(isCurrent ? Theme.paperDeep : Theme.card)
            .clipShape(.rect(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(isCurrent ? Theme.ink : Theme.hairline.opacity(0.5), lineWidth: isCurrent ? 1 : 0.5)
            }
        }
        .buttonStyle(.plain)
    }

    private func formatDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "yyyy/M/d"
        return f.string(from: d)
    }
}
