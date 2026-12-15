//
//  SuggestView.swift
//  Feature 4: 着回しが効く買い足し提案
//  Feature 5: 買うか迷ったらアプリに入れて、何度着回せるか考える
//

import SwiftUI
import SwiftData
import StoreKit

struct SuggestView: View {
    @Query private var items: [ClosetItem]
    @Query private var inspirations: [Inspiration]
    @Query(sort: \MaybeBuyItem.addedAt, order: .reverse) private var maybeItems: [MaybeBuyItem]

    @State private var showAddMaybe = false
    @State private var maybeDetail: MaybeBuyItem?

    @Environment(\.requestReview) private var requestReview
    @AppStorage("suggestCoreResultViewCount") private var coreResultViewCount = 0
    @AppStorage("hasRequestedReviewAfterValue") private var hasRequestedReview = false

    private var activeItems: [ClosetItem] { items.filter { $0.status == .active } }

    private var suggestions: [BuySuggestion] {
        OutfitSuggestionService.buySuggestions(for: activeItems, inspiredBy: inspirations)
    }

    var body: some View {
        ZStack {
            PaperBackground()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    EditorialHeader(
                        kicker: "ATELIER ADVICE",
                        title: "提案",
                        subtitle: "賢い買い足しと、購入前の答え合わせ。"
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    // Section 1: 着回し買い足し提案
                    SectionHeader(
                        title: "着回しが効く買い足し",
                        subtitle: "あと1着で、コーデの幅が広がります。"
                    )
                    if suggestions.isEmpty {
                        emptyAdvice("クローゼットにアイテムを登録すると、買い足し提案が表示されます。")
                    } else {
                        // Spec §3.4 (closest mapping): this app's core result = the
                        // outfit/buy-suggestion result list.
                        Color.clear
                            .frame(height: 0)
                            .onAppear {
                                AnalyticsManager.shared.trackCoreResultViewed(resultType: "outfit_suggestion")
                                coreResultViewCount += 1
                                if coreResultViewCount >= 2, !hasRequestedReview {
                                    hasRequestedReview = true
                                    requestReview()
                                }
                            }
                        VStack(spacing: 12) {
                            ForEach(suggestions) { sug in
                                SuggestionCard(suggestion: sug)
                                    .padding(.horizontal, 20)
                            }
                        }
                    }

                    // Section 2: 買うか迷ったら
                    SectionHeader(
                        title: "買うか迷ったら",
                        subtitle: "登録すると、何コーデ作れるかを試算します。"
                    )
                    .padding(.top, 8)

                    Button {
                        showAddMaybe = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: 18, weight: .light))
                            Text("候補に追加してみる")
                                .font(.mincho(14, weight: .bold))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Theme.inkMute)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .background(Theme.card)
                        .clipShape(.rect(cornerRadius: 4))
                        .overlay {
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Theme.gold.opacity(0.5), lineWidth: 0.5)
                        }
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)

                    if !maybeItems.isEmpty {
                        VStack(spacing: 12) {
                            ForEach(maybeItems) { mb in
                                MaybeBuyCard(item: mb, closet: activeItems)
                                    .onTapGesture { maybeDetail = mb }
                                    .padding(.horizontal, 20)
                            }
                        }
                    }

                    Spacer().frame(height: 100)
                }
            }
        }
        .sheet(isPresented: $showAddMaybe) {
            AddMaybeBuyView()
        }
        .sheet(item: $maybeDetail) { item in
            MaybeBuyDetailView(item: item)
        }
    }

    private func emptyAdvice(_ text: String) -> some View {
        Text(text)
            .font(.gothic(12))
            .foregroundStyle(Theme.inkMute)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(.rect(cornerRadius: 4))
            .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.hairline, lineWidth: 0.5) }
            .padding(.horizontal, 20)
    }
}

struct SectionHeader: View {
    let title: String
    let subtitle: String?
    init(title: String, subtitle: String? = nil) {
        self.title = title; self.subtitle = subtitle
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                Text("CHAPTER")
                    .font(.serifEditorial(9, weight: .medium))
                    .tracking(4)
                    .foregroundStyle(Theme.gold)
            }
            Text(title)
                .font(.mincho(20, weight: .bold))
                .foregroundStyle(Theme.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.gothic(11))
                    .foregroundStyle(Theme.inkMute)
            }
        }
        .padding(.horizontal, 20)
    }
}

// MARK: - Suggestion Engine

struct BuySuggestion: Identifiable {
    let id = UUID()
    let title: String
    let reason: String
    let symbol: String
    let category: ItemCategory
    let priority: Int
}

enum SuggestionEngine {
    static func suggest(for items: [ClosetItem]) -> [BuySuggestion] {
        guard !items.isEmpty else { return [] }
        var out: [BuySuggestion] = []
        let counts = Dictionary(grouping: items, by: \.category).mapValues(\.count)

        let tops = counts[.tops] ?? 0
        let bottoms = counts[.bottoms] ?? 0
        let outer = counts[.outer] ?? 0
        let shoes = counts[.shoes] ?? 0
        let bag = counts[.bag] ?? 0

        let hasWhiteTop = items.contains {
            $0.category == .tops && (
                $0.colorName.contains("ホワイト") || $0.colorName.contains("白")
            )
        }
        let hasBlackBottom = items.contains {
            $0.category == .bottoms && (
                $0.colorName.contains("ブラック") || $0.colorName.contains("黒")
            )
        }
        let hasBeigeOuter = items.contains {
            $0.category == .outer && (
                $0.colorName.contains("ベージュ") || $0.colorName.contains("ブラウン")
            )
        }
        let hasBlackShoes = items.contains {
            $0.category == .shoes && (
                $0.colorName.contains("ブラック") || $0.colorName.contains("黒")
            )
        }

        if !hasWhiteTop && tops > 0 {
            out.append(.init(
                title: "白のきれいめトップス",
                reason: "今のボトムスすべてに合わせやすく、清潔感が一気に出ます。",
                symbol: "tshirt", category: .tops, priority: 10
            ))
        }
        if !hasBlackBottom && bottoms < 4 {
            out.append(.init(
                title: "黒のテーパードパンツ",
                reason: "コーデの軸が増え、上に何を合わせても整います。",
                symbol: "rectangle.portrait", category: .bottoms, priority: 9
            ))
        }
        if !hasBeigeOuter && outer < 3 {
            out.append(.init(
                title: "ベージュ系の羽織りもの",
                reason: "春秋の出番が多く、手持ちのワンピース・パンツに合わせやすいです。",
                symbol: "jacket", category: .outer, priority: 8
            ))
        }
        if !hasBlackShoes && shoes < 3 {
            out.append(.init(
                title: "黒のローファーまたはパンプス",
                reason: "きれいめにも普段にも。1足あると安心の万能シューズ。",
                symbol: "shoe", category: .shoes, priority: 7
            ))
        }
        if bag < 2 {
            out.append(.init(
                title: "上品な小ぶりレザーバッグ",
                reason: "シーンを問わず、コーデの完成度を引き上げます。",
                symbol: "bag", category: .bag, priority: 6
            ))
        }
        if tops < 5 && tops > 0 {
            out.append(.init(
                title: "白シャツ・ブラウス",
                reason: "「迷ったらこれ」の万能トップスがもう1着あると安心です。",
                symbol: "tshirt", category: .tops, priority: 5
            ))
        }

        return out.sorted { $0.priority > $1.priority }
    }
}

struct SuggestionCard: View {
    let suggestion: BuySuggestion

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .strokeBorder(Theme.gold, lineWidth: 0.5)
                    .frame(width: 48, height: 48)
                Image(systemName: suggestion.symbol)
                    .font(.system(size: 20, weight: .ultraLight))
                    .foregroundStyle(Theme.ink)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(suggestion.title)
                    .font(.mincho(15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text(suggestion.reason)
                    .font(.gothic(11))
                    .foregroundStyle(Theme.inkSoft)
                    .lineSpacing(3)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }
}

// MARK: - Maybe Buy

struct MaybeBuyCard: View {
    let item: MaybeBuyItem
    let closet: [ClosetItem]

    private var matchCount: Int {
        ComboEngine.estimateCombos(for: item, with: closet)
    }

    private var verdictColor: Color {
        switch matchCount {
        case 0...3: return Theme.rose
        case 4...8: return Theme.gold
        default: return Theme.sage
        }
    }

    private var verdict: String {
        switch matchCount {
        case 0...3: return "もう少し検討を"
        case 4...8: return "悪くない選択"
        default: return "買う価値あり"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            Theme.card
                .frame(width: 80, height: 100)
                .overlay {
                    ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit)
                }
                .clipShape(.rect(cornerRadius: 3))

            VStack(alignment: .leading, spacing: 6) {
                Text(item.name)
                    .font(.mincho(14, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                if item.price > 0 {
                    Text("¥\(Int(item.price).formatted())")
                        .font(.serifEditorial(13))
                        .foregroundStyle(Theme.inkSoft)
                }
                HStack(spacing: 6) {
                    Circle().fill(verdictColor).frame(width: 6, height: 6)
                    Text("\(matchCount)コーデ作れそう")
                        .font(.gothic(10, weight: .semibold))
                        .foregroundStyle(verdictColor)
                }
                Text(verdict)
                    .font(.serifEditorial(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(verdictColor)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }
}

enum ComboEngine {
    /// Naive estimate: count items in compatible categories that share season/color affinity.
    static func estimateCombos(for maybe: MaybeBuyItem, with closet: [ClosetItem]) -> Int {
        let pairings: [ItemCategory: [ItemCategory]] = [
            .tops: [.bottoms, .outer, .shoes],
            .bottoms: [.tops, .outer, .shoes],
            .outer: [.tops, .bottoms, .shoes],
            .dress: [.outer, .shoes, .bag],
            .shoes: [.tops, .bottoms, .dress],
            .bag: [.tops, .dress, .outer],
            .accessory: [.tops, .dress],
            .other: [.tops, .bottoms],
        ]
        let allowed = Set(pairings[maybe.category] ?? [])
        let candidates = closet.filter { allowed.contains($0.category) }

        // If color is neutral, every match counts; otherwise mild filtering.
        let neutrals = ["ホワイト","ブラック","グレー","ベージュ","ブラウン","ネイビー","白","黒"]
        let isNeutral = neutrals.contains { maybe.colorName.contains($0) }

        if maybe.category == .tops || maybe.category == .bottoms {
            // pair with each item from primary other category
            let primary: ItemCategory = maybe.category == .tops ? .bottoms : .tops
            let partners = candidates.filter { $0.category == primary }
            let outers = candidates.filter { $0.category == .outer }.count
            let shoes = candidates.filter { $0.category == .shoes }.count
            let base = partners.count
            let multiplier = max(1, (outers + 1) * max(1, shoes))
            let combos = base * (isNeutral ? min(multiplier, 6) : min(multiplier, 3))
            return combos
        } else {
            return isNeutral ? candidates.count : max(0, candidates.count - 2)
        }
    }
}

struct AddMaybeBuyView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var existingItems: [ClosetItem]
    @State private var name: String = ""
    @State private var category: ItemCategory = .tops
    @State private var colorName: String = ""
    @State private var price: String = ""
    @State private var note: String = ""
    @State private var imageData: Data?
    @State private var isProcessingPhoto = false
    @State private var byeByeMatch: ByeByeEngine.Match?

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        PhotoPickerButton(imageData: $imageData, removesBackground: true, isProcessing: $isProcessingPhoto) {
                            Theme.card
                                .frame(height: 280)
                                .overlay {
                                    if imageData == nil {
                                        VStack(spacing: 8) {
                                            Image(systemName: "camera.viewfinder")
                                                .font(.system(size: 28, weight: .ultraLight))
                                            Text("候補を撮影・写真を選ぶ")
                                                .font(.gothic(12))
                                        }
                                        .foregroundStyle(Theme.inkMute)
                                    } else {
                                        ItemImage(data: imageData, contentMode: .fit)
                                    }
                                }
                                .clipShape(.rect(cornerRadius: 4))
                        }

                        FormSectionHeader(title: "アイテム名")
                        textfield($name, "例：黒のロングコート")

                        FormSectionHeader(title: "カテゴリー")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(ItemCategory.allCases) { c in
                                    Button(c.rawValue) { category = c }
                                        .buttonStyle(GoldChipStyle(selected: category == c))
                                }
                            }
                        }

                        FormSectionHeader(title: "カラー")
                        textfield($colorName, "例：ブラック")

                        FormSectionHeader(title: "価格（任意）")
                        textfield($price, "例：18000", keyboard: .numberPad)

                        FormSectionHeader(title: "メモ")
                        textfield($note, "気になっているお店、サイズなど")

                        Button { save() } label: { Text("候補に追加") }
                            .buttonStyle(InkButtonStyle())
                            .disabled(isProcessingPhoto)
                            .disabled(name.isEmpty)
                            .opacity(name.isEmpty ? 0.4 : 1)
                            .padding(.top, 6)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("買うか迷ったら")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }.foregroundStyle(Theme.ink)
                }
            }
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
    }

    private func textfield(_ b: Binding<String>, _ p: String, keyboard: UIKeyboardType = .default) -> some View {
        VStack {
            TextField(p, text: b)
                .keyboardType(keyboard)
                .font(.mincho(15))
                .padding(.vertical, 8)
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
        }
    }

    private func save() {
        if byeByeMatch == nil {
            if let match = ByeByeEngine.bestMatch(candidateCategory: category,
                                                  candidateColor: colorName,
                                                  candidateName: name,
                                                  in: existingItems) {
                byeByeMatch = match
                return
            }
        }
        insertItem()
    }

    private func insertItem() {
        let mb = MaybeBuyItem(
            name: name,
            category: category,
            colorName: colorName,
            price: Double(price) ?? 0,
            note: note,
            imageData: imageData
        )
        modelContext.insert(mb)
        dismiss()
    }
}

struct MaybeBuyDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: MaybeBuyItem
    @Query private var allItems: [ClosetItem]
    @State private var showTryOn = false

    private var closet: [ClosetItem] { allItems.filter { $0.status == .active } }
    private var combos: Int { ComboEngine.estimateCombos(for: item, with: closet) }

    private var verdictTitle: String {
        switch combos {
        case 0...3: return "もう少し検討を"
        case 4...8: return "悪くない選択"
        default: return "買う価値あり"
        }
    }
    private var verdictBody: String {
        switch combos {
        case 0...3:
            return "今のクローゼットだと、組み合わせの幅が限られそうです。これを買うなら、合わせる相手も一緒に考えましょう。"
        case 4...8:
            return "ある程度の着回しが見込めます。本当に好きなら、一押しできる選択。"
        default:
            return "手持ちと相性が良く、たくさんのコーデが作れそうです。長く使える一着になりそう。"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Theme.card
                            .frame(height: 360)
                            .overlay { ItemImage(data: item.imageData, fallbackSymbol: item.category.symbol, contentMode: .fit) }
                            .clipShape(.rect(cornerRadius: 4))

                        Text(item.name)
                            .font(.mincho(22, weight: .bold))

                        if item.price > 0 {
                            Text("¥\(Int(item.price).formatted())")
                                .font(.serifEditorial(15))
                                .foregroundStyle(Theme.inkSoft)
                        }

                        // Verdict
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                                Text("VERDICT")
                                    .font(.serifEditorial(10, weight: .medium))
                                    .tracking(4)
                                    .foregroundStyle(Theme.gold)
                            }
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text("\(combos)")
                                    .font(.serifEditorial(54, weight: .light))
                                    .foregroundStyle(Theme.ink)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("コーデ作れそう")
                                        .font(.gothic(11))
                                        .foregroundStyle(Theme.inkMute)
                                    Text(verdictTitle)
                                        .font(.mincho(15, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                }
                            }
                            Text(verdictBody)
                                .font(.mincho(13))
                                .foregroundStyle(Theme.inkSoft)
                                .lineSpacing(4)
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card)
                        .clipShape(.rect(cornerRadius: 4))
                        .overlay {
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
                        }

                        if !item.note.isEmpty {
                            Text(item.note)
                                .font(.mincho(13))
                                .foregroundStyle(Theme.inkSoft)
                        }

                        // Issue #1399 — 写真で全身に試着（まずは無料）。
                        Button { showTryOn = true } label: {
                            Text(item.tryOnImageData == nil ? "全身写真で試着して見る" : "試着イメージを見る")
                        }
                        .buttonStyle(InkButtonStyle(filled: false))

                        VStack(spacing: 10) {
                            Button {
                                item.decision = .bought
                                let h = UINotificationFeedbackGenerator(); h.notificationOccurred(.success)
                                dismiss()
                            } label: { Text("購入した") }
                                .buttonStyle(InkButtonStyle())

                            Button {
                                item.decision = .skipped
                                dismiss()
                            } label: { Text("見送る") }
                                .buttonStyle(InkButtonStyle(filled: false))
                        }
                        .padding(.top, 8)

                        Button(role: .destructive) {
                            modelContext.delete(item)
                            dismiss()
                        } label: {
                            Text("削除")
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
            .sheet(isPresented: $showTryOn) {
                TryOnView(item: item)
            }
        }
    }
}
