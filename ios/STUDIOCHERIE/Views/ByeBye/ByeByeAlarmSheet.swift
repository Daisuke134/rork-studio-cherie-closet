//
//  ByeByeAlarmSheet.swift
//  Feature: 断捨離ボックス「Bye-Bye box」 (#1400)
//
//  Rule 3 of the feature: warn before re-buying something you already let go.
//

import SwiftUI

struct ByeByeAlarmSheet: View {
    let match: ByeByeEngine.Match
    let onProceed: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Rectangle().fill(Theme.rose).frame(width: 14, height: 1)
                Text("ALMOST AGAIN")
                    .font(.serifEditorial(10, weight: .medium))
                    .tracking(4)
                    .foregroundStyle(Theme.rose)
            }

            Text(tr("これ、以前お別れした\n「%@」に似ていませんか？", match.name))
                .font(.mincho(21, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineSpacing(4)

            Text("バイバイボックスに残っています。同じ理由で後悔しないか、一度だけ思い出してみてください。")
                .font(.gothic(12))
                .foregroundStyle(Theme.inkSoft)
                .lineSpacing(4)

            VStack(spacing: 10) {
                Button(action: onCancel) {
                    Text("やめておく")
                }
                .buttonStyle(InkButtonStyle())

                Button(action: onProceed) {
                    Text("それでも登録する")
                }
                .buttonStyle(InkButtonStyle(filled: false))
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(Theme.paper)
        .presentationDetents([.height(420)])
    }
}
