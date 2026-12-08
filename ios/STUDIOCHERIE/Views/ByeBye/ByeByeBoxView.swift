//
//  ByeByeBoxView.swift
//  Feature: 断捨離ボックス「Bye-Bye box」 (#1400)
//
//  3 states, photos kept, and the "you almost bought this again" alarm.
//

import SwiftUI
import SwiftData

struct ByeByeBoxView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ClosetItem.addedAt, order: .reverse) private var items: [ClosetItem]

    @State private var stateFilter: ByeByeState = .wanting
    @State private var detail: ClosetItem?

    private var boxItems: [ClosetItem] { items.filter { $0.isInByeByeBox } }

    private var filtered: [ClosetItem] {
        boxItems.filter { $0.byeByeState == stateFilter }
    }

    private func count(_ state: ByeByeState) -> Int {
        boxItems.filter { $0.byeByeState == state }.count
    }

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                LazyVStack(spacing: 24) {
                    EditorialHeader(
                        kicker: "BYE-BYE BOX",
                        title: "お別れの記録",
                        subtitle: "手放した服を、写真と思い出で残します。"
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    summaryRow
                        .padding(.horizontal, 20)

                    stateSegment
                        .padding(.horizontal, 20)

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
        }
        .navigationTitle("Bye-Bye box")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $detail) { item in
            ByeByeItemDetailView(item: item)
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 10) {
            ForEach(ByeByeState.allCases) { state in
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(count(state))")
                        .font(.serifEditorial(26, weight: .light))
                        .foregroundStyle(Theme.ink)
                    Text(state.shortLabel)
                        .font(.gothic(9))
                        .foregroundStyle(Theme.inkMute)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Theme.card)
                .clipShape(.rect(cornerRadius: 4))
                .overlay {
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
                }
            }
        }
    }

    private var stateSegment: some View {
        HStack(spacing: 8) {
            ForEach(ByeByeState.allCases) { state in
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        stateFilter = state
                    }
                } label: {
                    Text(state.shortLabel)
                }
                .buttonStyle(GoldChipStyle(selected: stateFilter == state))
            }
        }
    }

    private var grid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
        ], spacing: 14) {
            ForEach(filtered) { item in
                ByeByeCard(item: item)
                    .onTapGesture { detail = item }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "hands.and.sparkles")
                .font(.system(size: 48, weight: .ultraLight))
                .foregroundStyle(Theme.inkMute)
            Text("「\(stateFilter.label)」の品はまだありません。")
                .font(.mincho(16))
                .foregroundStyle(Theme.inkSoft)
            Text("アイテム詳細から「バイバイボックスへ」を選ぶと、ここに残ります。")
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

struct ByeByeCard: View {
    let item: ClosetItem

    private var state: ByeByeState { item.byeByeState }

    private var badgeColor: Color {
        switch state {
        case .wanting: return Theme.rose
        case .done: return Theme.sage
        case .missed: return Theme.gold
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color(.secondarySystemBackground)
                .frame(height: 200)
                .overlay {
                    ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                        .padding(8)
                }
                .overlay(alignment: .topLeading) {
                    HStack(spacing: 4) {
                        Image(systemName: state.symbol)
                            .font(.system(size: 9, weight: .semibold))
                        Text(state.shortLabel)
                            .font(.gothic(9, weight: .semibold))
                    }
                    .foregroundStyle(Theme.paperDeep)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(badgeColor))
                    .padding(8)
                }
                .clipShape(.rect(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 2) {
                Text(item.subLabel.isEmpty ? item.category.rawValue : item.subLabel)
                    .font(.mincho(13, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                if !item.byeByeNote.isEmpty {
                    Text(item.byeByeNote)
                        .font(.gothic(10))
                        .foregroundStyle(Theme.inkMute)
                        .lineLimit(1)
                }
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

// MARK: - Detail

struct ByeByeItemDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: ClosetItem

    @State private var noteDraft: String = ""
    @State private var memoryPhoto: Data?

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        photoBlock

                        VStack(alignment: .leading, spacing: 8) {
                            Text(item.subLabel.isEmpty ? item.category.rawValue : item.subLabel)
                                .font(.mincho(24, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            if let at = item.byeByeAt {
                                Text("お別れした日: \(formatDate(at))")
                                    .font(.gothic(11))
                                    .foregroundStyle(Theme.inkMute)
                            }
                        }

                        statePicker

                        memoryPhotoBlock

                        VStack(alignment: .leading, spacing: 8) {
                            FormSectionHeader(title: "手放した理由（任意）")
                            TextField("例：サイズが合わなくなった", text: $noteDraft, axis: .vertical)
                                .font(.mincho(14))
                                .foregroundStyle(Theme.ink)
                                .padding(12)
                                .background(Theme.card)
                                .clipShape(.rect(cornerRadius: 4))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 4)
                                        .strokeBorder(Theme.hairline, lineWidth: 0.5)
                                }
                        }

                        Button {
                            saveAndRestore()
                        } label: {
                            Text("クローゼットに戻す")
                        }
                        .buttonStyle(InkButtonStyle(filled: false))
                        .padding(.top, 4)

                        Button(role: .destructive) {
                            modelContext.delete(item)
                            dismiss()
                        } label: {
                            Text("完全に削除（写真ごと消す）")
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
                    Button("閉じる") {
                        persistEdits()
                        dismiss()
                    }
                    .foregroundStyle(Theme.ink)
                }
            }
            .onAppear {
                noteDraft = item.byeByeNote
                memoryPhoto = item.byeByeMemoryPhotoData
            }
            .onDisappear { persistEdits() }
        }
    }

    private var photoBlock: some View {
        Color(.secondarySystemBackground)
            .frame(height: 300)
            .overlay {
                ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                    .padding(12)
            }
            .clipShape(.rect(cornerRadius: 4))
    }

    private var statePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            FormSectionHeader(title: "いまの気持ち")
            ForEach(ByeByeState.allCases) { state in
                Button {
                    item.byeByeState = state
                    let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                } label: {
                    HStack {
                        Image(systemName: state.symbol)
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Theme.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.label)
                                .font(.mincho(14, weight: .bold))
                                .foregroundStyle(Theme.ink)
                            Text(hint(for: state))
                                .font(.gothic(10))
                                .foregroundStyle(Theme.inkMute)
                        }
                        Spacer()
                        Image(systemName: item.byeByeState == state ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.byeByeState == state ? Theme.ink : Theme.hairline)
                    }
                    .padding(14)
                    .background(item.byeByeState == state ? Theme.paperDeep : Theme.card)
                    .clipShape(.rect(cornerRadius: 4))
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(item.byeByeState == state ? Theme.ink : Theme.hairline.opacity(0.5),
                                          lineWidth: item.byeByeState == state ? 1 : 0.5)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func hint(for state: ByeByeState) -> String {
        switch state {
        case .wanting: return "まだ手放していない。考え中の品。"
        case .done: return "手放した。写真として残しておく。"
        case .missed: return "惜しい。次に似た品を買いそうなら、教えます。"
        }
    }

    private var memoryPhotoBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            FormSectionHeader(title: "思い出の写真（任意）")
            PhotoPickerButton(imageData: $memoryPhoto) {
                Color(.secondarySystemBackground)
                    .frame(height: 180)
                    .overlay {
                        if memoryPhoto == nil {
                            VStack(spacing: 8) {
                                Image(systemName: "camera.viewfinder")
                                    .font(.system(size: 26, weight: .ultraLight))
                                Text("着ていた思い出の写真を1枚")
                                    .font(.gothic(11))
                            }
                            .foregroundStyle(Theme.inkMute)
                        } else {
                            ItemImage(data: memoryPhoto, contentMode: .fit)
                                .padding(8)
                        }
                    }
                    .clipShape(.rect(cornerRadius: 4))
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Theme.hairline, lineWidth: 0.5)
                    }
            }
        }
    }

    private func persistEdits() {
        item.byeByeNote = noteDraft
        item.byeByeMemoryPhotoData = memoryPhoto
        try? modelContext.save()
    }

    private func saveAndRestore() {
        item.byeByeNote = noteDraft
        item.byeByeMemoryPhotoData = memoryPhoto
        item.restoreFromByeByeBox()
        try? modelContext.save()
        dismiss()
    }

    private func formatDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "yyyy/M/d"
        return f.string(from: d)
    }
}
