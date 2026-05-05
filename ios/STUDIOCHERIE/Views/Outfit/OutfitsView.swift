//
//  OutfitsView.swift
//  Feature 3: 持っている服で理想に近づくコーデを組む
//

import SwiftUI
import SwiftData

struct OutfitsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Outfit.createdAt, order: .reverse) private var outfits: [Outfit]
    @Query private var items: [ClosetItem]

    @State private var showCreate = false
    @State private var detail: Outfit?

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                LazyVStack(spacing: 20) {
                    EditorialHeader(
                        kicker: "STYLING",
                        title: "コーデ",
                        subtitle: "手持ちの服で、理想に近づける。"
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    if outfits.isEmpty {
                        emptyState.padding(.top, 40)
                    } else {
                        VStack(spacing: 16) {
                            ForEach(outfits) { outfit in
                                OutfitCard(outfit: outfit, items: items)
                                    .onTapGesture { detail = outfit }
                                    .padding(.horizontal, 16)
                            }
                        }
                    }

                    Spacer().frame(height: 100)
                }
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        let h = UIImpactFeedbackGenerator(style: .medium); h.impactOccurred()
                        showCreate = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Theme.paper)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Theme.ink))
                            .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)
                    }
                    .padding(.trailing, 22)
                    .padding(.bottom, 100)
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            CreateOutfitView()
        }
        .sheet(item: $detail) { o in
            OutfitDetailView(outfit: o)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sparkles")
                .font(.system(size: 48, weight: .ultraLight))
                .foregroundStyle(Theme.inkMute)
            Text("最初のコーデを組んでみましょう")
                .font(.mincho(16))
                .foregroundStyle(Theme.inkSoft)
            Text("クローゼットのアイテムを組み合わせて、お気に入りを保存。")
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
    }
}

struct OutfitCard: View {
    let outfit: Outfit
    let items: [ClosetItem]

    private var resolved: [ClosetItem] {
        outfit.itemIDs.compactMap { id in items.first { $0.id == id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                ForEach(resolved.prefix(4)) { item in
                    Color(.secondarySystemBackground)
                        .frame(height: 130)
                        .overlay {
                            ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol)
                        }
                        .clipShape(.rect(cornerRadius: 3))
                }
                if resolved.count > 4 {
                    Color(.secondarySystemBackground)
                        .frame(height: 130)
                        .overlay {
                            Text("+\(resolved.count - 4)")
                                .font(.serifEditorial(18, weight: .light))
                                .foregroundStyle(Theme.ink)
                        }
                        .clipShape(.rect(cornerRadius: 3))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(outfit.title.isEmpty ? "無題のコーデ" : outfit.title)
                    .font(.mincho(15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    Text("\(resolved.count)アイテム")
                        .font(.gothic(10))
                    Text("·").foregroundStyle(Theme.hairline)
                    Text(formatDate(outfit.createdAt))
                        .font(.gothic(10))
                    if !outfit.wornDates.isEmpty {
                        Text("·").foregroundStyle(Theme.hairline)
                        Text("\(outfit.wornDates.count)回着用")
                            .font(.gothic(10))
                            .foregroundStyle(Theme.gold)
                    }
                }
                .foregroundStyle(Theme.inkMute)
            }
        }
        .padding(14)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }

    private func formatDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "yyyy/M/d"
        return f.string(from: d)
    }
}
