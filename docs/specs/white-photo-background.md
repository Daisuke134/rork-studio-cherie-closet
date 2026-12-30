# 服の写真を白背景で登録する

## 目的と範囲
STUDIO CHERIEの服の登録時、撮影または写真選択の後に背景を自動で白にする。現行版の登録は点数制限なしで無料。既存写真の一括変換は対象外。

旧版の経緯として、追加の利用者要望を受け、料金を今回の範囲へ追加する。旧順序は「白背景→再申請」、新順序は「白背景→無料枠と購読→まとめて再申請」。白背景は外部アプリで加工する手間をなくし、30点の無料枠で試してもらう。

## 現状と設計
変更前main `c9f1490` はSwiftUI / SwiftData、iOS 18以上。共有する `PhotoPickerButton` へ撮影導線と用途別の白背景処理を追加する。

- Apple Vision `VNGenerateForegroundInstanceMaskRequest` で前景を抽出し、純白へ合成する。画像は端末内で処理し、向きを補正して最大1400pxのJPEGへ保存する。
- クローゼットと購入候補だけ白背景処理とカメラを有効にする。インスピレーション写真は背景を維持する。
- 処理中は進捗を表示し、再選択と保存を無効化する。失敗は表示し、前の写真を維持して再撮影を案内する。白化に失敗した元画像を黙って保存しない。
- 新しい服に写真がある場合、種類を自動判定できず手動選択もない間は、登録ボタンを無効にし、手放した服との照合も保存も行わない。色だけ判定できた場合も同じ。写真の選択前や判定中に手で選んだ種類と色は、写真を差し替えても維持する。色は任意とし、手で全色を解除した場合も空のまま保存できる。
- 自動判定または手動選択した種類を照合と警告続行後の保存に使う。写真なしで種類も未選択の場合だけ従来どおりトップスを使う。画面試験では手で選んだボトムスが再起動後も詳細に残ることを確認する。
- [初回案内の「はじめる」で停止した試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52379670835)を受け、写真登録の画面試験3本は[成功した日英試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52358075305)と同じ日本語起動引数と案内順を使う。写真保存後の再起動にも日本語を指定し、登録データを消さない。
- 背景と服の区別はVisionの検出に依存する。着用人物の体やハンガーを服だけから分離する専用モデルは追加しない。服を1点ずつ撮る案内を出す。

比較: 外部APIは費用・画像送信が増える。独自MLモデルは不要な依存と配布サイズを増やす。既存対応OSで利用できるApple APIを採用する。

## 無料枠と購読（過去仕様、現行版では無効）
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
- [x] 画像・無料枠の関連テストとビルドを通し、読み取り専用の検証者で反証する。
- [x] 無料30点の境界とStoreKit購読・復元を実装し、ASCの月額210円商品を設定する。
- [x] 撮影画像の向き補正を検証し、審査用の月額プラン実画面を取得・登録する。
- [x] PR/main統合後のSHAから配布ビルドを作る。
- [x] 再申請して公式状態を確認する。

## 検証と外部設定
- 既存圧縮のテストで4200×2100px出力を再現し、1400px以下へ修正する。画像/無料30点境界の6テストがPASSする。
- iOS SimulatorのVision推論はCode9 `Could not create inference context`。対応実機用の推論テストをSimulatorではskipし、同じproduction `ForegroundExtractor.swift` をMac GPUでコンパイル・実行する。サンプルの木目背景除去と服色保持がPASSする。`scripts/verify-foreground.swift` が再実行手順である。ユーザー実物写真とiPhone実機の精度は未検証。
- 独立read-only検証で、foreground中の購読期限越えを検出し、Bool固定から検証済み有効期限と現在時刻の比較へ修正する。修正後の新規P1/P2、課金gate迂回、既存写真削除を検出しない。
- StoreKitTestのSKInternalError3は、Simulatorのad-hocテストアプリに開発用entitlementがないことによる。CLI限定で `STUDIOCHERIETests/StoreKitTest.entitlements` を指定する。Releaseの署名設定は変更しない。ローカル構成のreadbackに失敗したら購入APIを呼ばないguardをテストに置く。
- StoreKitTestで購入・復元・期限切れ、購入エラーの2テストがPASSする。検証済み購入TransactionとcurrentEntitlementsの反映には短い遅延があるため、購入成功時は検証済みTransactionの有効期限を直接採用する。期限切れテストはprovider反映を最大5秒待ち、最終的な登録制限をassertする。
- ASC group `22506387`、subscription `6826126956`、product `app.rork.xhozd938ie79zdqd5plem.closet.monthly` は審査待ち。日本の公式current priceはJPY210、日本を基準に既存アプリと同じ175地域の価格・販売対象を設定し、公式responseで確認する。
- 向き補正と実製品Viewの審査画面テストがPASSする。撮影テストは実StoreKitTestの商品価格JPY210、未購読状態、描画された210を確認し、終了時に元のroot画面へ戻す。XCTAttachmentで再取得できる。UIrunner固有の署名制約があるため、重複するUIrunner撮影テストを除去し、app-hostテストへ一本化する。
- ASC更新版 `277266d6-bde4-4e3f-92ec-0659b78493a5`（1.0.1）はWAITING_FOR_REVIEW。日本語・英語の更新内容、料金とEULAの追記、公式サイトURL、審査メモを反映する。既存スクリーンショットは引き継ぐ。審査用実画面は `docs/screenshots/closet-monthly-plan.png`、ASC screenshot `142206a3-c4b8-4f34-b45b-bd4cef93a574`、assetDeliveryState COMPLETE（1206×2622）を確認する。
- 審査は現行のVersion resourceとreviewSubmissionItems APIを使う。旧web attachのMISSING_METADATA preflightと、CLIの「初回はAPI不可」という古い案内を提出条件にしない。公開APIの準備状態、Appleの現行公式手順、実際のserver受理で判断する。
- 契約の集約判定にはpending alertがある一方、公式契約履歴は現行Developer Program契約active/accepted・pending=false。実際の提出APIは成功し、3対象すべてがWAITING_FOR_REVIEWとなる。
- PR #1をmain `9f21d9e78e615fb2ab5a725a9446902ba4f2ea4b` へ統合する。RorkのGitHub同期と新コードをDOMで確認する。公開フォームでSTUDIO CHERIE / 1.0.1を保存したRork自身のcommitは `39d00eed5a6da4d41331089bfd2a5772c040c9c8`。差分は表示名設定、空のConfig辞書、pbxprojの引用符整理で、機能コードの変更はない。
- 初回購読・新グループ・アプリ版を同じsubmissionへ追加する手順はApple公式を参照: https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase 。現行申請のID・状態は「現行の配布状態」を参照。
- Rorkの1.0.1 (2)申請フローはApple認証を通過するが、共有配布証明書 `3HYT4SA4GN` の秘密鍵がRorkにないためビルド前の段階で失敗する。公式証明書/profile照合で他アプリの参照を確認し、専用証明書による直接配布経路へ切り替える。
- 既存DISTRIBUTION 3本に加え、STUDIO CHERIE専用IOS_DISTRIBUTION証明書を追加する。秘密鍵はprivate SSOTへ保存する。Keychainを使わず、main由来のunsigned archiveをzsignのファイル署名で配布IPAにする。参考: https://github.com/zhlynn/zsign 。既存証明書の失効は行わない。
- 専用certificate `MDM9FMF82Y` とApp Store profile `WL8V3976WQ` の作成をAppleが受理する。公式GETでprofile ACTIVE・対象bundleと証明書の一致を確認し、ローカルで秘密鍵との一致・get-task-allow=falseを検証する。秘密鍵の正本はprivate credentials SSOTで、一時署名ファイルは署名後に除去する。
- 初回配布build 2の固定source・署名・upload・提出の証跡は `~/.local/share/anicca/releases/studio-cherie/1.0.1-2/release-evidence.json` を参照。現行build 3の配布状態は末尾を参照。

StoreKitテストの再実行（実行中のSimulatorを指定し、Keychainを使わない）:

```sh
rtk proxy xcodebuild test -project ios/STUDIOCHERIE.xcodeproj -scheme STUDIOCHERIE -testPlan Closet -destination 'platform=iOS Simulator,id=2DD080F2-F9F3-45DA-99E3-BAF4F1C60C1C' -only-testing:STUDIOCHERIETests/ClosetSubscriptionTests -parallel-testing-enabled NO -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- CODE_SIGN_INJECT_BASE_ENTITLEMENTS=YES CODE_SIGN_ENTITLEMENTS="$PWD/ios/STUDIOCHERIETests/StoreKitTest.entitlements"
```

## 実画面で見つかった説明文の配置
UIの表示依頼で、登録画面の写真欄に主ラベルと説明文の重なりを再現する。説明文のoverlayが主ラベル幅で折り返し、固定offsetでは高さを確保しないことが原因。説明文を既存VStackの末尾へ移し、通常の配置で高さを確保する。変更範囲はAddItemViewの写真placeholderと配布build番号だけ。写真処理・課金・保存契約は維持する。

完了条件は同じSimulator画面で重なりがなく、写真選択の案内を読めること。表示修正に専用テスト体系を増やさず、buildと実画面で確認する。修正版をmainへ統合し、審査用buildを差し替えて公式状態を確認する。旧順序は「提出済み画面を表示」、新順序は「配置修正→実画面を表示→修正版へ差し替え」。理由は実画面で自分が導入した重なりを確認するため。

- [x] 写真欄の説明文を通常レイアウトへ移し、実画面で重なりの解消を確認する。Debug buildが成功し、同じSimulatorの登録画面で主ラベルと説明文が独立した行に配置される。`docs/screenshots/closet-photo-registration.png` に保存する。
- [x] 修正後の画面をユーザーに表示し、PR #3をmain `233937743024dd60f70e92aec4cd475f44534c82` へ統合する。read-onlyレビューと既存CIはPASS。
- [x] 固定main由来のbuild 3へ差し替え、fresh contextのread-only検証者が親申請・3対象のWAITING_FOR_REVIEWとbuild関係を公式GETで確認する。

### 現行の配布状態
- 固定main `233937743024dd60f70e92aec4cd475f44534c82` の全78ファイルとrelease-sourceが一致する。iPhoneOS Release archiveが成功する。
- zsignのファイル署名後、main executableの権限を0755に戻してIPAを作る。署名検証はstrict/deepともPASS。独立検証でarm64/iPhoneOS、bundle・1.0.1/build 3・team・certificate/profile/entitlement・IPA全9エントリの一致、実行属性0755、テスト資材不在を確認する。
- 最終IPAのSHA256は `82688702028f4773e48e0bc04f29c88385d3d68f9cd00a8eaea7c73b967207ab`。Apple build `be288b79-9de9-4831-aff5-6857ccc5412e` はVALID / APP_STORE_ELIGIBLE、usesNonExemptEncryption=false。
- 旧build 2の申請 `aae01369-4998-49ba-ac6a-a25f90207e0d` を取り下げ、公式のCOMPLETEを確認してから差し替える。現行申請 `e663f6e1-3d1a-4bc6-8394-143b4ecabbc6` に同じappVersion・subscriptionVersion・subscriptionGroupVersionの3対象を含め、提出する。公式GETで親と3対象のWAITING_FOR_REVIEW、アプリ版のbuild 3参照を確認する。
- 現行receiptは `white-photo-background-release.json`。配布ファイル・公式応答・独立検証結果の永続保存先は `~/.local/share/anicca/releases/studio-cherie/1.0.1-3/`。

現在cursor: 実画面の表示とbuild 3への差し替え再申請が完了。Appleの審査結果は未確定。

## 1.0.9 写真と登録後の確認
1.0.8で写真選択後の説明が画像に重なり、撮影時の余白で服が小さく見える。登録・編集・理想・一覧・詳細の枠を縦3対4にそろえる。白背景処理は検出した全被写体を残して外の余白を除き、元の背景を残す選択肢も明示する。既存写真は書き換えない。「この状態で保存されます」と理想のタイトルは枠の下に置く。複数色は一覧・詳細でも読めるようにする。
- [x] 写真選択、保存、再起動、理想の表示、複数色と既存データの復元を検証。処理失敗を成功に含めない。
- [x] main由来の1.0.9をAppleへ提出し、App StoreとTestFlightの状態を別々に照合。
- [x] LINEで確認できた範囲と利用可能な版を案内。動画や作業順の確認は送らない。

### LINE全履歴の照合で追加する条件
- 初めて登録する際に、端末内保存と、iCloud未使用時の機種変更・アプリ削除前に必要なファイル保存を区別して案内する。手動で戻せる範囲は服と写真。
- 複数色の2色目以降もコーデと買い足し提案で使う。無料のまま1着目を登録できることを最初に示す。上記の30点上限は過去仕様で現行では無効。新しい課金は行わない。
- 全身試着は別途 #27 の画像送信同意・接続・品質確認が必要。写真表示の修正と区別する。

### 1.0.9 提出時の結果
- [iOSテスト](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49546603079)と[写真登録の操作テスト](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49553896684)で確認。Visionの切り抜きは別途ローカルで確認。復元の検証範囲はローカルデータ。実機間のiCloud同期は未確認。
- [mainの配布ビルド](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49549913816) 202612152257 は App Store 審査待ち。公開中は1.0.8。LINE返信は送信後に本文一致を確認。
- [ ] 外部TestFlightの審査申請はAppleの処理エラーで受付記録なし。次は申請状態を照合して外部審査の受付を確認する。App Store審査は重複申請しない。

## 1.0.10 横長の服の写真
横長に切り抜いた服の上下に茶色の帯が出る。登録・編集、一覧、詳細で写真の外側を白く補い、縦3対4の枠に袖と裾まで収める。保存画像と未登録時の表示を変えない。
- [x] 横長の写真の上下と中央を描画テストし、既存の縦長写真の両端と保存復元も確認する。
- [ ] main由来の同じビルドを内部TestFlightで2人が試せるようにする。
- [x] 1.0.10（202612171141）の本申請 `2e58bc72-5af1-4cc4-b8b2-a82fdcde29e4` をAppleが受付。申請とバージョンの両方が WAITING_FOR_REVIEW、公開設定は MANUAL。

### 1.0.10 署名
[修正前](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49957110971)の上下2点の失敗と[修正後](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49957419902)の27件成功を確認する。[初回の配布](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49959118195)は開発証明書の上限でarchive時に失敗し、アップロードに至らない。既存の証明書は失効させない。手動起動でローカル署名を選ぶ場合はmainの未署名.appをzipで取り出し、既存の配布証明書と有効なApp Storeプロファイルで署名する。iCloud、バージョン、署名を照合し、同じビルドをTestFlight先行で配布する。

### 1.0.10 配布の確認状況
- [x] [mainの配布ビルド](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/49960440141) `9d4f896fa7f8b3cd6a42f14d6146f86d4eb89c1b` を既存証明書で署名。実行属性0755、署名検証、公開版とのCloudKit権限一致を確認。Appleは1.0.10（202612171141）をVALIDとして受理。IPA SHA256 `16d17824c127000d7e10b3711d94506ae3d32f091a68fd82eb4b2f0ffc4c5b07`。
- [x] 不具合報告への返信と、外部テストがまだできない旨を添えた参加リンク・手順の案内をそれぞれ送信後に照合。招待URLや会話本文は公開しない。
- [x] 日英テスト手順、外部グループ割り当て、App Store下書きの更新情報と同一ビルド参照を確認。両方の事前検証で提出を妨げる項目は0件。
- [x] 外部審査の申請はCLIとWebでHTTP 422。受付記録がなく、同じビルドが内部テスト中のため、外部承認後に公開リンクで案内する順序から、[内部テスターをメールで招待](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)する方式に変更。外部審査の再送はしない。
- [ ] 1人はApp Store Connect承諾済み、内部TestFlight招待済み。もう1人は宛先の返信待ち。招待とインストールを区別する。
- [ ] 本申請を優先する依頼により、両名の試用後に提出する順序を変更。現在は審査待ちと内部テストを並行する。両名が利用可能になり、確認の返答または24時間以上の試用機会があり、未解決の不具合や保留希望がないことを公開前に確認する。

### #1396 服と写真の上書き更新試験

[再起動試験の端末ログ](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52688869198/artifacts/18216002865)では、写真の要求から iOS の PhotosFileProvider が画像を渡すまで約148秒かかる。両試験とも[同じ写真でプレビューまで約4秒の既存試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52423856108)と同じ `macos-26` を使う。1200×1500 の `shirt.jpg` をそのまま1回選び、「この状態で保存されます」が180秒以内に表示されなければ不合格とする。

- [x] 使い捨てのシミュレータで[1.0.10（202612171141）](https://github.com/Daisuke134/rork-studio-cherie-closet/pull/44/files)に試験用の服と写真を登録し、終了後に[1.0.11（202612262141）](https://github.com/Daisuke134/rork-studio-cherie-closet/issues/45#issuecomment-8093497963)を上書きする。両版は各ビルド元のコミットに固定し、計測を無効にする。旧版にない自動分類の表示を待たない。
- [x] 更新前後の編集画面に加え、試験用の服 `Shirt 1396` の保存画像を両版で読み出してデコードする。登録時は再圧縮されるため、試験用の元写真と縮小した画素を照合し、更新前後は服のIDと保存画像のバイト列の一致を要求する。説明文だけで合格にしない。初期案内が再表示されないことも確かめる。登録や写真の読み込みに失敗したら不合格。現行版の単純な再起動試験とは分ける。

[再起動試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52693405990/job/163075337794)と[上書き試験](https://github.com/Daisuke134/rork-studio-cherie-closet/actions/runs/52693405990/job/163163628294)が通った。上書き前後で服のIDと保存画像のSHAが一致し、元写真と保存画像の縮小画素の平均差は0.38。初期案内の再表示はない。[検証範囲と実機の残件](https://github.com/Daisuke134/anicca-ops/issues/1396#issuecomment-8216996238)を参照。

- [ ] 実機の更新と同じ試験用iCloudでの削除・再インストールは別に検証し、前後の画面と消失時の原因を[運営 #1396](https://github.com/Daisuke134/anicca-ops/issues/1396)へ残す。手動でのファイル復元とシミュレータの結果を自動復元の証拠には含めない。
