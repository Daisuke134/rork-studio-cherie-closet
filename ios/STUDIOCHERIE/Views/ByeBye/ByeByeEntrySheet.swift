//
//  ByeByeEntrySheet.swift
//  Feature: 断捨離ボックス「Bye-Bye box」 (#1400)
//
//  Entry point from an item detail: choose one of the three states and keep it.
//

import SwiftUI
import SwiftData

struct ByeByeEntrySheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: ClosetItem

    @State private var chosen: ByeByeState = .done
    @State private var note: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Rectangle().fill(Theme.gold).frame(width: 14, height: 1)
                                Text("BYE-BYE")
                                    .font(.serifEditorial(10, weight: .medium))
                                    .tracking(4)
                                    .foregroundStyle(Theme.gold)
                            }
                            Text("この品と、どうお別れしますか？")
                                .font(.mincho(22, weight: .bold))
                                .foregroundStyle(Theme.ink)
                                .lineSpacing(4)
                            Text("写真は消えません。あとから何度でも戻せます。")
                                .font(.gothic(11))
                                .foregroundStyle(Theme.inkMute)
                        }

                        ForEach(ByeByeState.allCases) { state in
                            Button {
                                chosen = state
                                let h = UISelectionFeedbackGenerator(); h.selectionChanged()
                            } label: {
                                HStack {
                                    Image(systemName: state.symbol)
                                        .font(.system(size: 15))
                                        .foregroundStyle(Theme.ink)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tr(state.label))
                                            .font(.mincho(14, weight: .bold))
                                            .foregroundStyle(Theme.ink)
                                        Text(hint(for: state))
                                            .font(.gothic(10))
                                            .foregroundStyle(Theme.inkMute)
                                    }
                                    Spacer()
                                    Image(systemName: chosen == state ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(chosen == state ? Theme.ink : Theme.hairline)
                                }
                                .padding(14)
                                .background(chosen == state ? Theme.paperDeep : Theme.card)
                                .clipShape(.rect(cornerRadius: 4))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 4)
                                        .strokeBorder(chosen == state ? Theme.ink : Theme.hairline.opacity(0.5),
                                                      lineWidth: chosen == state ? 1 : 0.5)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        FormSectionHeader(title: tr("手放した理由（任意）"))
                        TextField("例：サイズが合わなくなった", text: $note, axis: .vertical)
                            .font(.mincho(14))
                            .foregroundStyle(Theme.ink)
                            .padding(12)
                            .background(Theme.card)
                            .clipShape(.rect(cornerRadius: 4))
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(Theme.hairline, lineWidth: 0.5)
                            }

                        Button {
                            item.moveToByeByeBox(chosen, note: note)
                            try? modelContext.save()
                            let h = UINotificationFeedbackGenerator(); h.notificationOccurred(.success)
                            dismiss()
                        } label: {
                            Text("バイバイボックスへ")
                        }
                        .buttonStyle(InkButtonStyle())
                        .padding(.top, 4)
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
            }
        }
    }

    private func hint(for state: ByeByeState) -> String {
        switch state {
        case .wanting: return tr("まだ手放していない。考え中の品。")
        case .done: return tr("手放した。写真として残しておく。")
        case .missed: return tr("惜しい。次に似た品を買いそうなら、教えます。")
        }
    }
}
