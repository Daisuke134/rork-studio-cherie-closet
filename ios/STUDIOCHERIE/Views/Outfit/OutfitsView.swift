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
    @Query private var inspirations: [Inspiration]

    @State private var showCreate = false
    @State private var showAddItem = false
    @State private var detail: Outfit?
    @State private var suggestedDetail: SuggestedOutfit?
    @State private var favoritesOnly = false

    private var hasActiveItems: Bool {
        items.contains { $0.status == .active }
    }

    private var visibleOutfits: [Outfit] {
        favoritesOnly ? outfits.filter(\.isFavorite) : outfits
    }

    private var autoSuggestions: [SuggestedOutfit] {
        OutfitSuggestionService.suggest(from: items, inspiredBy: inspirations, limit: 4)
    }

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                LazyVStack(spacing: 20) {
                    EditorialHeader(
                        kicker: "STYLING",
                        title: tr("コーデ"),
                        subtitle: tr("手持ちの服で、理想に近づける。")
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    let suggestions = autoSuggestions
                    if suggestions.isEmpty {
                        VStack(spacing: 12) {
                            Text("ワンピース1着、またはトップスとボトムスを登録すると、コーデを提案します。")
                                .font(.gothic(14))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Theme.ink)
                            Button("服を追加") { showAddItem = true }
                                .buttonStyle(InkButtonStyle())
                        }
                        .padding(.horizontal, 20)
                    } else {
                        SectionHeader(
                            title: tr("理想に近づく提案"),
                            subtitle: tr("手持ちの服から、自動で組んだコーデ。")
                        )
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(suggestions) { sug in
                                    SuggestedOutfitCard(suggestion: sug)
                                        .onTapGesture {
                                            let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                                            suggestedDetail = sug
                                        }
                                }
                            }
                        }
                        .contentMargins(.horizontal, 20)
                    }

                    SectionHeader(
                        title: tr("保存したコーデ"),
                        subtitle: nil
                    )

                    HStack(spacing: 8) {
                        Button("すべて") { favoritesOnly = false }
                            .buttonStyle(GoldChipStyle(selected: !favoritesOnly))
                        Button("お気に入り") { favoritesOnly = true }
                            .buttonStyle(GoldChipStyle(selected: favoritesOnly))
                        Spacer()
                    }
                    .padding(.horizontal, 20)

                    if visibleOutfits.isEmpty {
                        if hasActiveItems { emptyState.padding(.top, 20) }
                    } else {
                        VStack(spacing: 16) {
                            ForEach(visibleOutfits) { outfit in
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
                        if hasActiveItems {
                            showCreate = true
                        } else {
                            showAddItem = true
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(Theme.paper)
                            .frame(width: 60, height: 60)
                            .background(Circle().fill(Theme.ink))
                            .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)
                    }
                    .accessibilityIdentifier("outfit-plus")
                    .accessibilityLabel(Text(hasActiveItems ? tr("コーデを組む") : tr("服を追加")))
                    .padding(.trailing, 22)
                    .padding(.bottom, 100)
                }
            }
        }
        .sheet(isPresented: $showAddItem) {
            AddItemView()
        }
        .sheet(isPresented: $showCreate) {
            CreateOutfitView()
        }
        .sheet(item: $detail) { o in
            OutfitDetailView(outfit: o)
        }
        .sheet(item: $suggestedDetail) { s in
            SuggestedOutfitDetailView(suggestion: s)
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
                    Theme.card
                        .frame(height: 130)
                        .overlay {
                            ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                        }
                        .clipShape(.rect(cornerRadius: 3))
                }
                if resolved.count > 4 {
                    Theme.card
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
                HStack(spacing: 8) {
                    Text(outfit.title.isEmpty ? tr("無題のコーデ") : outfit.title)
                        .font(.mincho(15, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                    Spacer()
                    Button {
                        outfit.isFavorite.toggle()
                        let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                    } label: {
                        Image(systemName: outfit.isFavorite ? "heart.fill" : "heart")
                            .font(.system(size: 18))
                            .foregroundStyle(outfit.isFavorite ? Theme.rose : Theme.inkMute)
                            .frame(width: 36, height: 36)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(outfit.isFavorite ? tr("お気に入りから外す") : tr("お気に入りに保存"))
                }
                HStack(spacing: 8) {
                    Text(tr("%@アイテム", String(resolved.count)))
                        .font(.gothic(10))
                    Text("·").foregroundStyle(Theme.hairline)
                    Text(outfit.createdAt, format: .dateTime.year().month(.defaultDigits).day())
                        .font(.gothic(10))
                    if !outfit.wornDates.isEmpty {
                        Text("·").foregroundStyle(Theme.hairline)
                        Text(tr("%@回着用", String(outfit.wornDates.count)))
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
}

struct SuggestedOutfitCard: View {
    let suggestion: SuggestedOutfit

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                HStack(spacing: 4) {
                    ForEach(suggestion.items.prefix(3)) { item in
                        Theme.card
                            .frame(width: 70, height: 96)
                            .overlay {
                                ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                            }
                            .clipShape(.rect(cornerRadius: 2))
                    }
                }
                Text("AI")
                    .font(.serifEditorial(9, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Theme.paper)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Theme.ink)
                    .padding(6)
            }
            Text(suggestion.rationale)
                .font(.gothic(10))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(2)
                .frame(width: 220, alignment: .leading)
        }
        .padding(10)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.gold.opacity(0.4), lineWidth: 0.5)
        }
    }
}

struct SuggestedOutfitDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let suggestion: SuggestedOutfit
    @State private var title: String = ""
    @State private var saveAsFavorite = true

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 8) {
                            Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                            Text("AUTO STYLING")
                                .font(.serifEditorial(10, weight: .medium))
                                .tracking(4)
                                .foregroundStyle(Theme.gold)
                        }
                        Text("理想に近づく提案")
                            .font(.mincho(24, weight: .bold))

                        Text(suggestion.rationale)
                            .font(.gothic(12))
                            .foregroundStyle(Theme.inkSoft)
                            .lineSpacing(4)

                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8),
                        ], spacing: 8) {
                            ForEach(suggestion.items) { item in
                                VStack(alignment: .leading, spacing: 4) {
                                    Theme.card
                                        .frame(height: 180)
                                        .overlay {
                                            ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                                        }
                                        .clipShape(.rect(cornerRadius: 3))
                                    Text(item.subLabel.isEmpty ? tr(item.category.rawValue) : item.subLabel)
                                        .font(.mincho(11, weight: .bold))
                                        .lineLimit(1)
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("コーデ名")
                                .font(.serifEditorial(10, weight: .medium))
                                .tracking(3)
                                .foregroundStyle(Theme.gold)
                            TextField("例：さわやかきれいめ", text: $title)
                                .font(.mincho(15))
                                .padding(.vertical, 8)
                            Rectangle().fill(Theme.hairline).frame(height: 0.5)
                        }
                        .padding(.top, 6)

                        Toggle(isOn: $saveAsFavorite) {
                            Text("お気に入りとして保存")
                                .font(.gothic(13))
                                .foregroundStyle(Theme.ink)
                        }
                        .tint(Theme.rose)

                        Button {
                            saveOutfit()
                        } label: { Text("このコーデを保存") }
                            .buttonStyle(InkButtonStyle())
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

    private func saveOutfit() {
        let outfit = Outfit(
            title: title.isEmpty ? tr("提案コーデ") : title,
            itemIDs: suggestion.items.map(\.id),
            inspirationID: nil,
            memo: suggestion.rationale
        )
        outfit.isFavorite = saveAsFavorite
        modelContext.insert(outfit)
        let h = UINotificationFeedbackGenerator(); h.notificationOccurred(.success)
        dismiss()
    }
}
