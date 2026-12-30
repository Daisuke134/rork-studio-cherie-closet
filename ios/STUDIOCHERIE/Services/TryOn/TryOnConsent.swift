//
//  TryOnConsent.swift
//  Issue #1399 — explicit, versioned consent before any photo leaves the device.
//
//  Chie / RIE are the first real users; the copy is written for them, not for
//  a legal template. Version bumps re-ask, so a wording change cannot silently
//  ride on an old "同意".
//

import Foundation

enum TryOnConsent {
    static let version = 1
    static let title = tr("写真の取り扱いについて")

    static let summary = tr("全身写真は、この端末にだけ保存されます。試着のために、服の写真と一緒に外部の生成サービスへ送信されます。")

    static let points: [String] = [
        tr("送信先は、試着画像を作る外部サービス（FASHN）です。当社のサーバーには保存しません。"),
        tr("送信する写真は埋め込み形式で渡すため、外部サービスの履歴には写真そのものは残りません。"),
        tr("生成された試着画像は、外部サービス側で約60分で消えます。端末に保存した分だけが残ります。"),
        tr("写真を学習に使うことはありません（外部サービスの規約で、明示の同意がない限り学習に使わないとされています）。"),
        tr("同意はいつでも取り消せます。取り消すと全身写真は端末から削除され、次の試着時に再確認します。"),
    ]

    static func requiresConsent(grantedVersion: Int?) -> Bool {
        (grantedVersion ?? 0) < version
    }
}
