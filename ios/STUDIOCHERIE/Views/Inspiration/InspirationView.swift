//
//  InspirationView.swift
//  Feature 2: 理想のコーデ・なりたい人の写真を登録
//

import SwiftUI
import SwiftData

struct InspirationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Inspiration.addedAt, order: .reverse) private var inspirations: [Inspiration]

    @State private var showAdd = false
    @State private var detail: Inspiration?

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
    ]

    var body: some View {
        ZStack {
            PaperBackground()

            ScrollView {
                LazyVStack(spacing: 20) {
                    EditorialHeader(
                        kicker: "INSPIRATION",
                        title: "理想のコーデ",
                        subtitle: "なりたい人を、たくさん集めましょう。"
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    if inspirations.isEmpty {
                        emptyState.padding(.top, 40)
                    } else {
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(inspirations) { inspo in
                                Color(.secondarySystemBackground)
                                    .frame(height: cardHeight(for: inspo))
                                    .overlay {
                                        ItemImage(data: inspo.imageData, fallbackSymbol: "heart")
                                    }
                                    .overlay(alignment: .bottomLeading) {
                                        if !inspo.title.isEmpty {
                                            Text(inspo.title)
                                                .font(.mincho(11, weight: .bold))
                                                .foregroundStyle(Theme.paper)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Theme.ink.opacity(0.7))
                                                .clipShape(.rect(cornerRadius: 2))
                                                .padding(8)
                                        }
                                    }
                                    .clipShape(.rect(cornerRadius: 4))
                                    .onTapGesture { detail = inspo }
                            }
                        }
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
                        showAdd = true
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
        .sheet(isPresented: $showAdd) {
            AddInspirationView()
        }
        .sheet(item: $detail) { inspo in
            InspirationDetailView(inspiration: inspo)
        }
    }

    private func cardHeight(for inspo: Inspiration) -> CGFloat {
        // Pseudo-random varying heights for editorial masonry feel
        let h = abs(inspo.id.hashValue)
        let options: [CGFloat] = [220, 260, 300, 240]
        return options[h % options.count]
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "heart")
                .font(.system(size: 48, weight: .ultraLight))
                .foregroundStyle(Theme.inkMute)
            Text("理想のスタイルを集めましょう")
                .font(.mincho(16))
                .foregroundStyle(Theme.inkSoft)
            Text("雑誌の切り抜き、Pinterest、街で見かけた人。")
                .font(.gothic(11))
                .foregroundStyle(Theme.inkMute)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

struct AddInspirationView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var imageData: Data?
    @State private var isProcessingPhoto = false
    @State private var title: String = ""
    @State private var note: String = ""
    @State private var tagInput: String = ""
    @State private var tags: [String] = []

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(spacing: 20) {
                        PhotoPickerButton(imageData: $imageData, isProcessing: $isProcessingPhoto) {
                            Color(.secondarySystemBackground)
                                .frame(height: 360)
                                .overlay {
                                    if imageData == nil {
                                        VStack(spacing: 8) {
                                            Image(systemName: "photo.on.rectangle.angled")
                                                .font(.system(size: 32, weight: .ultraLight))
                                            Text("理想の写真を選ぶ")
                                                .font(.gothic(12))
                                        }
                                        .foregroundStyle(Theme.inkMute)
                                    } else {
                                        ItemImage(data: imageData)
                                    }
                                }
                                .clipShape(.rect(cornerRadius: 4))
                        }

                        VStack(alignment: .leading, spacing: 16) {
                            FormSectionHeader(title: "タイトル")
                            inkField($title, "例：清潔感のあるきれいめ")

                            FormSectionHeader(title: "タグ")
                            HStack {
                                TextField("追加してEnter", text: $tagInput)
                                    .font(.mincho(14))
                                    .onSubmit(addTag)
                                Button("追加", action: addTag)
                                    .font(.gothic(11))
                                    .foregroundStyle(Theme.gold)
                            }
                            .padding(.vertical, 8)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(Theme.hairline).frame(height: 0.5)
                            }
                            if !tags.isEmpty {
                                FlowChips(tags: tags) { tag in
                                    tags.removeAll { $0 == tag }
                                }
                            }

                            FormSectionHeader(title: "メモ")
                            inkField($note, "雰囲気、シーン、好きなところ")
                        }

                        Button { save() } label: { Text("理想に追加") }
                            .buttonStyle(InkButtonStyle())
                            .disabled(isProcessingPhoto)
                            .padding(.top, 6)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("理想を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private func inkField(_ text: Binding<String>, _ placeholder: String) -> some View {
        VStack {
            TextField(placeholder, text: text)
                .font(.mincho(15))
                .padding(.vertical, 8)
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
        }
    }

    private func addTag() {
        let t = tagInput.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !tags.contains(t) else { return }
        tags.append(t)
        tagInput = ""
    }

    private func save() {
        let inspo = Inspiration(imageData: imageData, title: title, tags: tags, note: note)
        modelContext.insert(inspo)
        dismiss()
    }
}

struct FlowChips: View {
    let tags: [String]
    var onRemove: (String) -> Void

    var body: some View {
        let cols = [GridItem(.adaptive(minimum: 80), spacing: 6)]
        LazyVGrid(columns: cols, alignment: .leading, spacing: 6) {
            ForEach(tags, id: \.self) { tag in
                HStack(spacing: 4) {
                    Text(tag).font(.gothic(11))
                    Image(systemName: "xmark").font(.system(size: 8))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Theme.card)
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 0.5))
                .clipShape(Capsule())
                .onTapGesture { onRemove(tag) }
            }
        }
    }
}

struct InspirationDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let inspiration: Inspiration
    @State private var showCreateOutfit = false

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Color(.secondarySystemBackground)
                            .frame(height: 460)
                            .overlay { ItemImage(data: inspiration.imageData) }
                            .clipShape(.rect(cornerRadius: 4))

                        if !inspiration.title.isEmpty {
                            Text(inspiration.title)
                                .font(.mincho(22, weight: .bold))
                                .foregroundStyle(Theme.ink)
                        }

                        if !inspiration.tagsRaw.isEmpty {
                            FlowChips(tags: inspiration.tagsRaw) { _ in }
                        }

                        if !inspiration.note.isEmpty {
                            Text(inspiration.note)
                                .font(.mincho(13))
                                .foregroundStyle(Theme.inkSoft)
                        }

                        Button { showCreateOutfit = true } label: {
                            Text("この理想でコーデを組む")
                        }
                        .buttonStyle(InkButtonStyle())
                        .padding(.top, 12)

                        Button(role: .destructive) {
                            modelContext.delete(inspiration)
                            dismiss()
                        } label: {
                            Text("削除")
                                .font(.gothic(12))
                                .foregroundStyle(Theme.rose)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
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
            .sheet(isPresented: $showCreateOutfit) {
                CreateOutfitView(targetInspiration: inspiration)
            }
        }
    }
}
