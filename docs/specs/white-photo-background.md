# 服の写真を白背景で登録する

## 目的と範囲
STUDIO CHERIEの服の登録時、撮影または写真選択の後に背景を自動で白にする。30点まで無料、31点目から月額210円のApp Store購読で登録を継続できる更新版を再申請する。既存写真の一括変換は対象外。

追加の利用者要望を受け、料金を今回の範囲へ追加する。旧順序は「白背景→再申請」、新順序は「白背景→無料枠と購読→まとめて再申請」。白背景は外部アプリで加工する手間をなくし、30点の無料枠で試してもらう。進行中の課金や提出effectはまだない。

## 現状と設計
main `c9f1490` はSwiftUI / SwiftData、iOS 18以上。`PhotoPickerButton` が写真を圧縮し、クローゼット・購入候補・インスピレーションが共有する。カメラの権限説明はあるが撮影導線はない。

- Apple Vision `VNGenerateForegroundInstanceMaskRequest` で前景を抽出し、純白へ合成する。画像は端末内で処理し、向きを補正して最大1400pxのJPEGへ保存する。
- クローゼットと購入候補だけ白背景処理とカメラを有効にする。インスピレーション写真は背景を維持する。
- 処理中は進捗を表示し、再選択と保存を無効化する。失敗は表示し、前の写真を維持して再撮影を案内する。白化に失敗した元画像を黙って保存しない。
- 背景と服の区別はVisionの検出に依存する。着用人物の体やハンガーを服だけから分離する専用モデルは追加しない。服を1点ずつ撮る案内を出す。

比較: 外部APIは費用・画像送信が増える。独自MLモデルは不要な依存と配布サイズを増やす。既存対応OSで利用できるApple APIを採用する。

## 無料枠と購読
- クローゼットの登録アイテム数（アクティブ・保管庫・断捨離BOX合計）が30未満なら無料登録。既存31点以上も閲覧・コーデ・削除を維持し、データを消さない。購入候補と参考写真はこの枠に含めない。
- 31点目の登録前に価格と月額自動更新を表示し、Apple StoreKit 2の確認画面で本人が購入する。強制購入や自動課金開始はしない。
- プロダクトIDは `app.rork.xhozd938ie79zdqd5plem.closet.monthly`、期間ONE_MONTH、日本価格210円。実価格表示はStoreKitのdisplayPriceを使う。ASCで210円が選べなければ勝手に別価格へ置換しない。
- StoreKitで検証できた有効な購読だけで枠を解除する。購入取消・承認待ち・失敗は登録枠を解除しない。復元と購読管理の導線を置く。解約/期限切れでも既存写真は削除しない。

根拠: https://developer.apple.com/documentation/vision/vngenerateforegroundinstancemaskrequest （HTML取得は本文なし、公式ドキュメントJSONでiOS17以上と前景マスクの仕様を確認）。

公式サイト: https://aniccaai.com/studio-cherie 。サイト本文とApp Storeへのリンクを実取得して確認。既存App StoreのプライバシーポリシーURLは https://studiocherie.official.ec/privacy 。アプリ内に両方を区別して掲載する。

## 完了条件
白背景への合成と前景色保持、向きと最大寸法、無効画像の失敗を自動検証する。服の登録だけに適用されることを呼び出し元で確認し、iOSビルドを通す。PRをmainへ統合し、そのSHAから署名済み更新版を作り、App Store Connectの再申請状態を公式readbackで確認する。署名や提出に不足がある場合はexact blockerと現在cursorを記録する。

## 実行TODO（正本）
- [x] 最新mainと実際の呼び出し元を確認し、専用worktreeを作る。
- [x] 白背景合成・サイズ・失敗のテストを先に失敗させる。
- [x] 端末内処理、撮影導線、処理中の保存防止を実装する。
- [ ] 関連テストとビルドを通し、読み取り専用の検証者で反証する。
- [ ] 無料30点の境界とStoreKit購読・復元を実装し、ASCの月額210円商品を設定する。
- [ ] PR/main統合後のSHAから配布ビルドを作る。
- [ ] 再申請して公式状態を確認する。

## 検証と外部設定
- 既存圧縮のテストで4200×2100px出力を再現し、1400px以下へ修正する。画像/無料30点境界の6テストがPASSする。
- iOS SimulatorのVision推論はCode9 `Could not create inference context`。対応実機用の推論テストをSimulatorではskipし、同じproduction `ForegroundExtractor.swift` をMac GPUでコンパイル・実行する。サンプルの木目背景除去と服色保持がPASSする。`scripts/verify-foreground.swift` が再実行手順である。ユーザー実物写真とiPhone実機の精度は未検証。
- 独立read-only検証で、foreground中の購読期限越えを検出し、Bool固定から検証済み有効期限と現在時刻の比較へ修正する。修正後の新規P1/P2、課金gate迂回、既存写真削除を検出しない。
- StoreKitTestの初回はSKInternalError3。ad-hoc署名・TestPlanでローカルStoreKit環境を明示して診断する。途中のディスク容量不足によるインストール失敗は価格設定の成功と混同しない。
- ASC group `22506387`、subscription `6826126956`、product `app.rork.xhozd938ie79zdqd5plem.closet.monthly` を下書き作成する。日本の公式current price readbackはJPY210。価格設定のstdoutが容量不足で失敗するが、再送せず公式readbackで既反映を確認する。
- Rorkは既存Googleセッションで既存projectへ到達し、正しいGitHub接続先とApp Store提出ボタンを確認する。現在はBuild/Submitをまだ実行しない。

現在cursor: StoreKitローカル課金テスト、審査用の実画面スクリーンショット、ASCメタデータ。
