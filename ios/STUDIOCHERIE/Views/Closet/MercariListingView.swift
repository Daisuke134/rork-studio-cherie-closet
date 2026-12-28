//
//  MercariListingView.swift
//  メルカリ出品サポート: 出品文を自動生成し、写真と一緒に共有する。
//  フリマ向け公開出品APIが無いため、自動出品はできない（正直に明示）。
//  2026-12-26 LINE要望。
//

import SwiftUI
import UIKit

struct MercariListingView: View {
    @Environment(\.dismiss) private var dismiss
    let item: ClosetItem
    @State private var copied = false

    private var draft: MercariListingDraft { MercariListingGenerator.draft(for: item) }

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        EditorialHeader(
                            kicker: "MERCARI",
                            title: "メルカリに出す",
                            subtitle: "日本版メルカリへの出品は、日本国内でご利用ください。"
                        )

                        if let data = item.imageData, let image = UIImage(data: data) {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 260)
                                .frame(maxWidth: .infinity)
                                .clipShape(.rect(cornerRadius: 4))
                        }

                        Text("日本語の出品文を作りました。")
                            .font(.gothic(13))
                            .foregroundStyle(Theme.ink)

                        field(label: tr("商品名（%@/40文字）", String(draft.title.count)), value: draft.title)
                        field(label: tr("商品の説明"), value: draft.description)
                        field(label: tr("価格の目安"), value: tr("¥%@（目安です。相場に合わせて調整してください）", draft.suggestedPrice.formatted()))

                        Button {
                            UIPasteboard.general.string = draft.shareText
                            copied = true
                            let h = UINotificationFeedbackGenerator()
                            h.notificationOccurred(.success)
                        } label: {
                            Text(tr(copied ? "コピーしました" : "出品文をコピーする"))
                        }
                        .buttonStyle(InkButtonStyle())

                        shareButton

                        Text("コピーした出品文をメルカリに貼り付け、内容を確認してから出品してください。写真は共有ボタンから保存・送信できます。")
                            .font(.gothic(11))
                            .foregroundStyle(Theme.inkMute)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer().frame(height: 60)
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

    private var shareButton: some View {
        Button {
            var items: [Any] = [draft.shareText]
            if let data = item.imageData, let image = UIImage(data: data) {
                items.insert(image, at: 0)
            }
            let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let root = scene.windows.first?.rootViewController {
                var top = root
                while let presented = top.presentedViewController { top = presented }
                vc.popoverPresentationController?.sourceView = top.view
                top.present(vc, animated: true)
            }
        } label: {
            Text("写真と出品文を共有する")
                .font(.gothic(14, weight: .semibold))
                .tracking(2)
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .overlay { Rectangle().strokeBorder(Theme.ink, lineWidth: 1) }
        }
        .buttonStyle(.plain)
    }

    private func field(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.gothic(10, weight: .semibold))
                .foregroundStyle(Theme.gold)
            Text(value)
                .font(.gothic(13))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Theme.hairline.opacity(0.5), lineWidth: 0.5)
        }
    }
}
