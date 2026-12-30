# STUDIO CHERIE の日本語と英語

[利用者から届いた声](https://github.com/Daisuke134/anicca-ops/blob/main/team/cherie/FEEDBACK.md) のうち、英語で使いたいという要望とメルカリの地域の案内をまとめて扱う。画面の見た目と無料の範囲は保つ。

## 表示の約束

- アプリの言語設定に合わせ、タブ、服の登録・編集、コーデ、提案、診断、写真、手放し、バックアップ、出品補助、通知、権限の説明を日本語と英語で使えるようにする。ブランドと商品名、入力された記録はそのまま見せる。
- SwiftUI の固定した見出しには標準の文字列リソースを使う。変数で渡す文、組み立てる文、通知も同じ辞書を参照する。[Appleの仕様](https://developer.apple.com/documentation/swiftui/localizedstringkey)に従い、保存済みの区分名は表示時にだけ翻訳する。色と分類の保存値、識別子、解析用の値、写真、iCloudの形式は維持する。
- 日本のメルカリへの出品は日本国内での利用が前提と、本人が最後に出品を確定する場所の近くに示す。[日本版の規約](https://static.jp.mercari.com/tos)に合わせ、海外の別サービスと区別する。出品先へ渡す日本語の下書きと、アプリ内の英語の説明を区別する。外部への自動送信はしない。
- 本人が同意して選んだ全身写真は端末内で解析する。輪郭が取れない場合も肩幅と腰幅の比、首から足首までの長さに占める脚の割合を使うと日英で示す。医療判断ではなく服選びの目安とし、写真なしでも質問に進める。首・肩・腰・足首の座標に非有限値や画像の範囲外の値があれば、整数への変換や推定に進まず質問を案内する。

## 確かめ方

- [日英の画面記録](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52348492474)では、日本語の購入前の案内とプロフィールに遷移前の画像が残った。04 は「はじめる」、18 は診断を始めるボタンが見えてから画面を記録する。元の言語で登録した服は言語を変えても残す。
- 写真の選択肢は明るいシステムの背景に合わせて濃い文字で表示する。写真の登録、背景を残す操作、キャンセルを両言語で読み分けられることを07の写真選択画面で確認する。クローゼット全体の配色は保つ。

[4組の単体試験がMac未割当で終了した記録](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52366329586/job/161970833359)を受け、服の登録・保存・手放しを確かめる `acceptance-1400.yml` は[日英の画面試験が通ったIntel Mac](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52358075305)とXcode 26で実行する。4組すべてを直列で検査し、45分の上限と失敗時の記録を保つ。

[日英の画面試験で2回ともMacの割当がなかった](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52331480364/attempts/2)ため、`languages.yaml` は [Intel 用の macOS 15](https://github.com/actions/runner-images#available-images) で実行する。Xcode 26 と Java 17 を使い、準備を含む上限は90分とする。他の画面試験は macOS 26 と40分を保つ。割当不足と画面での失敗を区別し、両言語の検査と画像が揃ったときだけ合格とする。

[日英の最初の試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52279332042) はアプリを先に開き、両言語でホーム画面を撮って失敗した。[Maestro の言語引数](https://github.com/mobile-dev-inc/Maestro/blob/cli-2.14.0/maestro-ios-driver/src/main/kotlin/util/IOSLaunchArguments.kt#L5-L20) を使い、試験の開始後にアプリを開く。日本語で作った服を消さず、英語で同じ服が見えることを確かめる。

- [日英のプロフィール画面で止まった試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52307564950)を回帰条件とする。日英とも設定を上にスワイプして固定タブの上に再紹介の行を表示する。英語で再起動したら「Shirt JA」を確認してから再紹介を開き、「Continue」を確認する。「理想」は集計欄と区別してタブの識別子で押し、追加ボタンが表示されてから撮影する。
- 日英とも写真の選択肢を撮影したら、ポップオーバーの外をタップする。「写真から選ぶ」または「Choose from Library」が消えてから服の名前を入力する。
- 両言語のキーと引数、写真の権限の文、地域の注意、保存する値と表示する言葉の区別を検査する。既存の日本語データを読み、言語を変えたときも同じデータが残ることを確かめる。
- シミュレータでは Release でも iCloud に接続せず、同じ端末内の永続ストアを使う。実行バイナリ内の文字列は権限の証明にならない。[日英両方で CloudKit 初期化時に停止した記録](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52284868888)を回帰条件とし、実機の同期経路は維持する。
- [日英の服登録で止まった試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52322677258/job/161821156577)では日本語キーボードを閉じる前に失敗した。服名の一行入力を改行キーで確定し、色選択、登録、英語への切替後の同じ服と色の確認を残す。保存前の中断はデータ消失に数えない。
- 既存のビルドと画面検査を使う。日英で同じ経路をたどり、文字切れ、別の言語の取り残し、ラベルとボタンの対応を画像で確認する。試験用の作業領域だけを使い、実際の服や招待に触れない。
- ソースの統合、画面の確認、1.0.13 より新しい TestFlight の処理結果を分けて記録する。公開ストアの対応言語は公開後に読み取る。今回の変更で本番公開、課金の変更、購入、連絡は行わない。
