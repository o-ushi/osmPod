# osmPod Flutter 化 — Claude Code 向け実装指示

このファイルは、現行の SwiftUI 版 osmPod を Flutter へ移植するときの作業指示である。実装担当は、このファイルのステップを上から順に進める。前のステップの合格条件を満たすまで、次のステップに進んではいけない。

いきなり全機能を一度に移植しない。画面の見た目、データ互換、再生の挙動は、それぞれ別の段階で固める。

手順の型は osmStroll の Flutter 化（`/Users/osam/Developer/com.osamushikubo/osmStroll ALL/osmStroll/docs/flutter-port-instructions.md`）と同じである。osmStroll の地図・スポット・写真の仕様は持ち込まない。osmStroll が後から osmEmbroidery 風に見た目を作り直した経緯も、この指示の範囲では持ち込まない。

## 使い方（人間 → Claude Code）

まとめて進められる場合:

```text
docs/flutter-port-instructions.md を読んで、ステップを上から順に実施して。
前のステップの合格条件を満たすまで次へ進まないこと。
1ステップ終わるごとに docs/flutter-port-progress.md へ書くこと。
```

区切る場合:

```text
docs/flutter-port-instructions.md のステップ N だけ実施して。
ステップの境界を越えないこと。完了後は実施内容の要約だけ報告して。
```

## 0. 絶対条件

1. **正は Swift 版。** 仕様がこの指示と Swift の実装で食い違ったら、先に Swift の該当ファイルを読み、動いている挙動を正とする。推測で新機能を足さない。
2. **見た目は Swift 版とそっくりにする。** Material の標準見た目、独自の配色、独自のカード、独自の余白に置き換えない。色・角丸・文字サイズ・ライブラリ構成・iPad 横の2ペインは Swift 版に合わせる。
3. **アプリアイコンは流用する。** 新しいアイコンを描かない。
4. **ゾンビ機能は移植しない。** 下の「移植しないもの」に挙げたものは、Flutter 側に作らない。
5. **同じ処理は最初から1か所にまとめる。** Swift 版でコピーされている処理を、Flutter でもコピーしない。
6. **Swift 版のソースは、この移植作業では書き換えない。** 参照専用。
7. **開発中の Bundle ID は Swift 版と分ける。** 実機に入っている Swift 版 `com.osamushikubo.osmPod` を上書きしない。開発用は `com.osamushikubo.osmPod.flutter` を使う。共有拡張の開発用は `com.osamushikubo.osmPod.flutter.ShareImport`。置き換え出荷の判断は、全ステップ合格後に別途行う。
8. **最初の完成対象は iPhone と iPad。** Android は、iOS の見た目とデータ互換と再生が合格してから別作業にする。この指示の範囲では Android 向けの作り込みをしない。
9. **1ステップ終わるごとに** `docs/flutter-port-progress.md` へ、やったこと、確認したこと、未確認のことを書く。確認していない項目を合格と書かない。
10. **再生の正は1系統。** アプリ内ボタン、ミニプレーヤー、ロック画面、コントロールセンター、リモートコマンド、シェイクが、別々の再生状態を持たない。

## 1. 作業場所

- Swift 版のルート: このリポジトリ
- Flutter プロジェクト: `flutter/osm_pod/`
- 進捗: `docs/flutter-port-progress.md`
- 手順の参考（地図アプリ。仕様は流用しない）: `/Users/osam/Developer/com.osamushikubo/osmStroll ALL/osmStroll/docs/flutter-port-instructions.md` と、同リポジトリの `flutter/osm_stroll/`

Flutter プロジェクトを作る前に、ステップ1の読み取り確認を終える。

## 2. 参照する Swift 版

最低限、次を読んでから実装する。

| 領域 | ファイル |
|---|---|
| 起動・スタートアップ・使い方・スワイプ | `App/osmPodApp.swift` |
| ライブラリと iPad 横分割 | `Views/Main/MainView.swift`, `docs/claude-code-ipad-split-and-playback-bugs.md` の作業A |
| フォルダ・番組・エピソード行 | `Views/Main/GroupSectionView.swift`, `ShowRowView.swift`, `EpisodeRowView.swift`, `FolderEditView.swift`, `LibrarySortMenu.swift` |
| 再生画面・ミニプレーヤー | `Views/Main/PlayerView.swift` |
| 再生本体 | `Services/AudioPlayerService.swift`, `NowPlayingSyncCoordinator.swift` |
| 番組追加 | `Views/AddShow/AddShowView.swift`, `PodcastSearchView.swift`, `PodcastDiscoveryAIView.swift`, `PodcastShowPreviewSheet.swift`, `ShareImportSheet.swift` |
| エピソード検索 | `Views/EpisodeSearch/EpisodeSearchView.swift`, `ShowEpisodePickerView.swift`, `AddEpisodeToGroupSheet.swift` |
| 設定・再生オプション・プライバシー | `Views/Main/SettingsView.swift` |
| データ管理・番組管理 | `Views/Main/DataManagementView.swift` |
| iCloud | `Views/Main/CloudSyncSettingsView.swift`, `Services/ICloudSyncManager.swift` |
| ヘルプ・プラン | `Views/Main/HelpView.swift`, `PlanManagementView.swift` |
| データ | `Models/Show.swift`, `Episode.swift`, `Group.swift`, `LibraryExportModels.swift`, `ShowTransfer.swift` |
| 書き出し取り込み | `Services/LibraryImportExportService.swift` |
| RSS・検索・登録 | `Services/FeedParserService.swift`, `ITunesPodcastSearchService.swift`, `PodcastShowRegistration.swift`, `FeedRegistrationService.swift`, `RelatedShowsService.swift`, `RSSURLExtractor.swift` |
| ローカルファイル | `Services/LocalFileImportService.swift`, `LocalFolderBookmarkStore.swift`, `BookmarkedFilePlaybackPreparer.swift`, `CloudFilePreparationState.swift`, `Views/Main/CloudFilePreparationOverlay.swift` |
| ダウンロード | `Services/EpisodeDownloadService.swift` |
| 共有拡張 | `osmPodShare/ShareViewController.swift`, `Shared/ShareImportStorage.swift`, `Services/ShareImportCoordinator.swift` |
| 設定値 | `Services/AppSettings.swift`, `LanguageSettings.swift`, `AppLanguage.swift`, `PlanStore.swift`, `ThirdPartyDataConsent.swift` |
| 既定フォルダ | `Services/SampleShowsSeedService.swift`（型名は `DefaultLibrarySeed`）, `FavoriteFolderService.swift` |
| 色 | `Services/AppPalette.swift` |
| 文言 | `Services/LocalizedStrings.swift` |
| 機能の説明 | `docs/app-store-metadata-ja.md`, `docs/privacy-policy-ja.md` |
| 向きと提出条件 | `docs/claude-code-ipad-split-and-playback-bugs.md` の作業A、`docs/app-store-privacy-checklist.md` |

画面を作るときは、対応する Swift の View を開いたままにする。記憶で再現しない。

再生の不具合修正の経緯は `docs/claude-code-ipad-split-and-playback-bugs.md` の作業B・C・D にある。Flutter 版でも、終わり際の再再生、ランダムオフでの番組飛び、15秒戻るの跳ね返りを最初から起こさない。

## 3. 見た目の固定値

ライトモードのみ。ダークモードは作らない。色の正は `Services/AppPalette.swift`。

| 用途 | 値 |
|---|---|
| シーン背景 / ブランド青 | `#3D5993` |
| アクセント | `#007AFF` |
| アクセント上の文字 | `#FFFFFF` |
| サブ画面背景 | `#F2F2F7` |
| カード塗り | `#FFFAF2` |
| カード枠 | `#F5C799` |
| カード左の帯 | `#FF9933` |
| カード枠線幅 | 1 |
| カード上の文字 | `#1A1A1F` |
| カード上の補助文字 | `#61616B` |
| シーン上の文字 | `#FFFFFF` |
| シーン上の補助文字 | 白の 70%（`0xB3`） |
| 危険 | `#FF3B30` |
| 成功 | `#34C759` |

ライブラリはブランド青の地に、クリーム色のフォルダカードを置く。設定・ヘルプ・番組追加などのサブ画面は `#F2F2F7`。青シーン上のステータスバー文字は白、サブ画面では黒。シートや全画面を閉じたあとも、この切り替えが残らないこと。

ミニプレーヤーは角丸 14。再生画面の再生ボタンは 68pt。

iPad 横の右ペイン幅は、画面幅の 40% と 420pt の小さい方。左がライブラリ、右が再生。

## 4. アイコン

ホーム画面アイコンの原本（出荷中の Swift 版が使っているもの）:

`Assets.xcassets/AppIcon.appiconset/appstore.png`

アプリ内表示用:

- 通常: `Assets.xcassets/AppImage.imageset/`
- FREE: `Assets.xcassets/AppImageFree.imageset/`

使い方画面の図:

- `Assets.xcassets/chrome_ai_copy_button.imageset/chrome_ai_copy_button.png`

使わないもの（ステップ1で、出荷アイコンと絵柄が違うことを再確認する）:

- `Assets.xcassets/AppIcons/`
- `Assets.xcassets/AppIconsFree/`

Flutter のランチャーアイコンは、上の `appstore.png` から生成する。絵柄を描き直さない。透過が無い原本なので、透過を足さない。

Swift 版は、FREE のときホーム画面アイコンを切り替えていない。アプリ内のスタートアップ・ヘルプ・プラン画面だけ、FREE なら `AppImageFree` を出す。Flutter 版も同じにする。ホーム画面アイコンの切り替えは作らない。

## 5. 移植しないもの

次は Swift 版に残っているが、画面から到達しないか、表示も編集もしない。Flutter には作らない。ステップ1で、本当に到達しないかを自分で再確認する。

- `Views/Main/FolderDropBar.swift`。どこからも `FolderDropBar(` されていない
- `AppLanguage.detectSystemLanguage()`。定義だけで、初回の言語決定には使われていない
- 初期化時に消している旧テーマキー `osmPod.colorTheme` / `osmPod.rowStyle` / `osmPod.sceneCustom` / `osmPod.sceneR` / `osmPod.sceneG` / `osmPod.sceneB`。設定画面にもう無い
- ファイル名 `SampleShowsSeedService.swift` が示す「サンプル番組の投入」。中身は既定フォルダ3件だけ。サンプル番組は入れない
- ホーム画面の FREE アイコン切り替え。Swift 版に処理が無い
- Android 向けの作り込み

データ互換のために残すもの:

- ローカル番組の識別子 `local://imported-files`、`local://…`、`localfile://…`、`localfolder://…`。画面の新規登録経路が複数あっても、既存ライブラリの再生と書き出しで落とさない
- 書き出し形式は version 2 を読み書きする。古い version の取り込みは Swift の `LibraryImportExportService` に合わせる
- お気に入りフォルダは名前ではなく `isFavoriteRoot` で識別する。フラグが無い既存データ向けの、言語別デフォルト名での移行も Swift 版に合わせる

使い方画面 `OsmUsageView` と設定の `showUsageScreen` は、osmStroll と違い **到達する**。移植する。スタートアップをオフにすると、使い方もオフになる。

開発者モード（設定最下部の 40pt を7回タップ）と、開発者モード中のログ共有も到達する。移植する。`PlanManagementView` の `#if DEBUG` プラン切り替えとは別物なので、混ぜない。

## 6. Flutter 側で最初から1か所にまとめるもの

Swift 版で分かれている次の処理は、Flutter では共有関数または共有ウィジェットにする。画面ごとにコピーしない。

- 再生の正。再生・一時停止・シーク・15秒戻る／進む・次へ・終了処理。アプリ内、ミニプレーヤー、リモート、シェイクが同じ入口を使う
- シーク後に、シーク前の時刻サンプルで表示を上書きしない処理
- エピソード終了を1回だけ処理し、終わり付近の stall で末尾を巻き戻さない処理
- ランダムオフの「次」。今の番組の、ライブラリ並びの隣。別番組へは、番組に次が無く、かつ「別のエピソードを自動再生する」がオンのときだけ
- キーボードを閉じる処理
- アートワークの読み込みとキャッシュ。一覧サムネイルと再生画面で同じキャッシュを使い、表示サイズだけ引数にする
- FREE の番組3件・フォルダ5件の上限チェックと、上限に達したときの案内
- RSS URL の抽出。共有拡張、Google AI 画面、直接入力が同じ規則を使う
- フィード URL の重複判定。既に登録済みの番組を二重に作らない
- ローカル音声 URL（`local://` / `localfile://` / `localfolder://`）から再生用ファイルを解決する処理
- File Provider 上のファイル準備中オーバーレイ
- シート右上の閉じるボタン。戻るボタンは出さず、下スワイプと左端スワイプで戻る
- 「…」メニュー。ボタン下に右端を揃えて出し、外側タップで閉じる
- 言語コードの解決。設定の `appLanguage` を使う。未設定の登録既定は `en`
- プランに応じたアプリ内アイコン画像の選択
- DEBUG のプラン切り替え UI
- 開発者モードの7回タップと、ログ共有前の説明

状態管理は1系統に決める。画面ごとに別のやり方を混ぜない。最初の候補は、osmStroll の Flutter 版と同じ `ChangeNotifier`。選んだ理由を進捗ファイルに書く。

再生エンジンは iOS では `AVPlayer` / `AVAudioSession` / `MPNowPlayingInfoCenter` / `MPRemoteCommandCenter` を Swift 側に残し、Flutter からは操作と状態購読だけにする。Flutter の音声パッケージで Now Playing とバックグラウンド再生を作り直さない。stall 復帰、配信元が遅い表示、終わり際の処理、リモートとの同期は、Swift 版の `AudioPlayerService` と `NowPlayingSyncCoordinator` を正とする。

日本語書体と SF Symbols は、osmStroll の Flutter 版が iOS チャネルで端末から借りている。同じ必要があれば同じ方針でよい。アプリに書体を同梱しない。Material のアイコンで SF Symbols を置き換えない。

## 7. データと互換

番組・エピソード・フォルダの項目は Swift のモデルに合わせる。

番組 `Show`:

- `title`, `feedURL`（一意）, `artworkURL`, `createdAt`, `isNew`
- 所属フォルダは複数可

エピソード `Episode`:

- `number`, `title`, `audioURL`（一意）, `artworkURL`, `publishedAt`, `summary`
- `playbackPosition`, `totalDuration`, `sortOrder`
- `isPlayed`, `isFavorite`, `isNew`
- `downloadedAudioPath`
- 所属フォルダは複数可（番組横断でフォルダへ入れたエピソード）

フォルダ `Folder`:

- `name`, `iconName`, `sortOrder`, `createdAt`
- `isFavorite`, `isNew`, `isFavoriteRoot`
- 親子。ルートの並びは常に `sortOrder`
- 番組と、フォルダ直下のエピソード
- お気に入りからのショートカット `FavoriteFolderPin`

ローカル保存は端末内。SwiftData のストアを直接読む処理は、最初の移植では作らない。既存データの移行は、Swift 版が書き出した JSON を Flutter 版が取り込めることで行う。Swift 版を Flutter 版で置き換えて出荷すると決めたあとの、端末内ストア引き継ぎは、この指示の範囲外。

設定キーと既定値は Swift 版に合わせる。特に次を外さない。

- `appLanguage` の登録既定は `en`。端末言語では決めない
- `showStartupScreen` の既定は true
- `showUsageScreen` の既定は true
- `dateFormat` の既定は `yyyy/MM/dd`
- `shakeRewindSeconds` の既定は 15。設定範囲は 5〜180、5秒刻み
- `folderOrderOption` の既定は `name`。古い値 `manual` は `name` として読む
- `episodeOrderOption` の既定は `date`
- フォルダ・エピソードの昇順既定は true
- 触覚は既定オフ。強さの既定は `medium`。iPad では触覚の設定を出さない
- 操作音は既定オフ。音量の既定は 0.5
- `skipPlayedEpisodes` / `hidePlayedEpisodes` / `autoPlayEnabled` / `randomModeEnabled` の既定は false
- `autoPlayOrder` の既定は `newest`
- iCloud 同期は既定オフ
- 検索同意 `privacy.searchConsent.version`。未決定のあいだは、起動時にプライバシー画面で同意か拒否を求める
- FREE は番組 3 件、フォルダ 5 件まで。商品 ID は `com.osamushikubo.osmPod.upgrade`
- プラン保存キーは `osmPod_plan`

初回、フォルダが0件のときだけ、次のルートフォルダをこの順で作る。

1. お気に入り（アイコン `star`、`isFavoriteRoot`）
2. あとで聴く（アイコン `clock`）
3. 学習（アイコン `book.closed`）

名前は、そのときの表示言語の既定名。既存フォルダがある場合は入れない。

書き出し JSON `OsmPodLibraryExport` version 2:

- `rootFolders`（名前、アイコン、順序、子、番組の feedURL、フォルダ直下エピソード）
- `orphanShowFeedURLs`
- `showAssignments`
- `episodeStates`（再生済み、再生位置、長さ、新着、お気に入り）
- `settings`（言語、シェイク秒数、並び、触覚、操作音、再生済みスキップ／非表示）

iCloud のキーは `osmPod-sync-v1` と `osmPod-sync-v1-ts`。中身はライブラリ全体の同じ JSON。1つの値は 1 MB 未満。ダウンロード音声、画像、ローカルファイルのブックマークは同期しない。日時は ISO 8601。Swift 版が読めない小数秒を、書き出しの既定にしない。

同じ feedURL の番組、同じ audioURL のエピソードは、取り込みで二重にしない。Swift 版の取り込み規則と食い違う場合は、ステップ1で進捗に書き、ステップ6までに決める。

バックグラウンド再生のため、`UIBackgroundModes` に `audio` を入れる。URL scheme の本番値は `osmpod`。共有拡張は `osmpod://import-shared-shows` で本体を開く。受け渡しは名前付きペーストボード `com.osamushikubo.osmPod.shareImport`。App Group は使っていない。

## 8. 画面の骨格

向きと提出条件は Swift 版と同じ。

- `UIRequiresFullScreen` は true
- iPhone は縦のみ
- iPad は縦・上下逆さま・横左・横右
- `TARGETED_DEVICE_FAMILY` は iPhone と iPad
- 判定に `horizontalSizeClass` だけを使わない。iPad は縦でも横でも regular になる

iPhone、iPad 縦、iPad の上下逆さま:

- 1カラムのライブラリ
- 再生中は下にミニプレーヤー
- ミニプレーヤーをタップすると再生シート
- 下タブは無い

iPad かつ横向き（幅 > 高さ）:

- 左がライブラリ、右が再生
- 右幅は画面幅の 40% と 420pt の小さい方
- ミニプレーヤーは出さない
- 再生シートは出さない
- 左のエピソードをタップすると、その場で再生が始まり、右の表示が切り替わる
- 何も再生していないときは、右は空の案内
- 設定・番組追加・ヘルプ・フォルダ編集などはシートのまま
- 横から縦へ戻しても、再生は途切れない

ライブラリのヘッダー（右、白）:

- 次のエピソード
- ランダム再生（おまかせ）
- 並び替え
- 「…」

「…」の項目:

- 番組情報を更新
- 番組を追加
- フォルダを作成
- エピソードをフォルダへ追加
- 設定
- プラン管理
- ヘルプ

検索はナビゲーションバーの検索欄。対象はエピソード題、概要、番組名。空のときは検索を消して一覧へ戻れる。

ライブラリの左端から右へスワイプすると、設定のスタートアップがオンのとき、スタートアップ（使い方がオンなら使い方）へ戻る。シートやプッシュ中は戻さない。

起動順:

1. 検索同意が未決定なら、プライバシー画面で同意か拒否を求める
2. スタートアップ（設定オン、かつ URL 起動でないとき）
3. 使い方（設定オンのとき）
4. 本体

他アプリや共有から URL で呼ばれた起動では、その回のスタートアップと使い方を出さない。

## 9. ステップ

各ステップは「読む → 作る → 確認する → 進捗を書く」の順で行う。確認は、可能な範囲で iPhone シミュレータと iPad シミュレータの両方で行う。再生、バックグラウンド、ロック画面、シェイク、共有拡張、ローカルファイル、アイコンは、実機が使えるなら実機でも見る。

### ステップ1 — 読み取り確認。まだ Flutter を書かない

やること:

- この指示と、第2節のファイルを読む
- 「移植しないもの」が、本当に画面から到達しないかを自分で再確認する
- 到達する機能を見つけたら、移植対象に戻し、進捗ファイルに理由を書く
- 再生の終わり、次へ、シーク、Now Playing の正を、`AudioPlayerService` と `NowPlayingSyncCoordinator` で追う
- ローカルファイルの3経路（コピーする `importFiles`、ブックマークするファイル選択、フォルダ登録）が、画面のどのボタンから呼ばれるかを書く
- 出荷アイコン `appstore.png` と `AppIcons` / `AppIconsFree` の 1024 を見比べる

合格:

- 進捗ファイルに、移植する画面一覧と、移植しない一覧がある
- 再生の正、次エピソードの選び方、ローカルファイルの識別子が書いてある
- Flutter プロジェクトはまだ作っていない

### ステップ2 — 空の Flutter アプリとアイコン

やること:

- `flutter/osm_pod/` を作る
- 表示名は `osmPod`
- 開発用 Bundle ID は `com.osamushikubo.osmPod.flutter`
- 最低 iOS は Swift 版と同じ 17.0
- iPhone は縦のみ。iPad は縦・上下逆さま・横左・横右
- `UIRequiresFullScreen` は true
- ライトモード固定
- `UIBackgroundModes` に `audio` を入れる（この段階では再生しなくてよい）
- 第4節の `appstore.png` からランチャーアイコンを設定する
- 起動して、ホーム画面アイコンが Swift 版と同じ絵柄であることを確認する
- 向きは、ソースの Info.plist に横を足してビルド設定と二重にしない。Swift 版と同じく、アプリターゲットのビルド設定で持つ。確認はビルド後の `.app` の Info.plist を `plutil -p` で見る

合格:

- アプリが起動する
- アイコンが原本と同じで、描き直しや別画像になっていない
- Swift 版の Bundle ID を使っていない
- ビルド後の Info.plist で、iPhone は縦のみ、iPad は4方向、`UIRequiresFullScreen` が true

### ステップ3 — 色、文字、共通部品

やること:

- 第3節の色をテーマとして固定する
- フォルダカード、ナビバー、ヘッダーボタン、「…」メニュー、閉じるボタン、ミニプレーヤーの枠、設定のクリーム行を共通部品にする
- まだライブラリデータは持たなくてよい。部品の見本画面で、Swift 版のライブラリと設定画面の背景に寄せる
- 青シーン上のステータスバーは白、サブ画面は黒

合格:

- ライブラリ背景がブランド青、カードがクリーム色、左帯がオレンジ
- 設定背景が `#F2F2F7`
- Material の紫や標準カードのままになっていない

### ステップ4 — 文言

やること:

- ja / en / vi を入れる
- 文言の正は Swift の `LocalizedStrings` と、プライバシー画面の `PrivacyText`
- 第5節の未使用文言は入れない
- アプリ内の言語切り替えを先に作り、端末言語より設定を優先する
- 既定の登録値は `en`。ただし初回表示の確認では、日本語に切り替えて Swift 版と同じ文言が出ることを見る
- 日付形式は設定の `dateFormat` に従う

合格:

- 3言語で、同じ項目が同じ意味の文言になる
- 言語を変えると、見本画面の文言が切り替わる

### ステップ5 — データ層だけ

やること:

- 番組、エピソード、フォルダ、お気に入りピンの保存、読み込み、削除
- 設定の保存
- 既定フォルダ3件の投入規則
- フィード URL 重複判定、FREE の件数上限、ローカル URL の判定を共有関数にする
- UI は、保存したフォルダ名・番組名・エピソード題を出す確認画面だけでよい

合格:

- アプリを終了して開き直してもライブラリが残る
- 初回だけ既定フォルダ3件が入る
- 同じ feedURL の番組が二重にならない
- データベースが開けないときに、Swift 版のようにストアを消して作り直さない。消すとライブラリが全部消える。失敗時の案内は進捗に書き、このステップではデータを消さない

### ステップ6 — 書き出しと取り込み

やること:

- version 2 の JSON 書き出しと取り込み
- フォルダ・番組を選んでの部分書き出し。Swift 版の `DataManagementView` に合わせる
- Swift 版が書き出した JSON を取り込める
- Flutter 版が書き出したファイルを、形式として Swift 版が読める内容にする
- 取り込み後、RSS 番組はフィードを取り直してエピソードを揃える。再生状態は `episodeStates` から戻す
- ローカル番組は、相手端末にファイルが無いので、Swift 版と同じく再生できないことを残してよい。識別子は落とさない

合格:

- Swift 版の書き出しを Flutter 版へ取り込める
- 取り込んだフォルダ階層、番組、エピソード状態、設定のうち書き出し対象が欠けない
- この段階では iCloud を作らない

### ステップ7 — 起動と骨格

やること:

- 検索同意の初回画面
- スタートアップ画面
- 使い方画面。図は `chrome_ai_copy_button`
- ライブラリの1カラム
- iPad 横の2ペイン判定。右はまだ空の再生案内でよい
- 左端スワイプでスタートアップへ戻る
- 起動時に、前回のエピソードを一時停止状態で復元する準備。再生エンジン本体はステップ9

合格:

- 同意未決定の初回は、プライバシー画面が先に出る
- iPhone では1カラム
- iPad 横では左ライブラリ・右再生になり、ミニプレーヤーが出ない
- iPad 縦では2ペインにならない
- 使い方画面が出る。スタートアップをオフにすると使い方も出ない

### ステップ8 — ライブラリ

やること:

- フォルダの開閉、サブフォルダ、番組、エピソード行
- 新着、再生中、再生済みの表示。再生済み非表示
- 検索、並び替え
- フォルダ作成・編集、アイコン選択
- 番組とエピソードのドラッグでフォルダへ入れる
- 行のスワイプで編集と削除
- エピソードをフォルダへ追加する検索
- フォルダ内の再生中エピソードへのジャンプ
- 引っ張って更新。更新処理がインジケータ終了でキャンセルされないこと
- 「…」メニュー
- 行の見た目を Swift 版のカードに合わせる

合格:

- 既定のルート並びは `sortOrder`
- サブフォルダの既定並びは名前、エピソードの既定並びは日付
- 検索が題・概要・番組名に効く
- 2ペインでは、エピソードタップで右が切り替わる準備ができている。再生本体は次以降でよいが、選択状態は見える
- FREE でフォルダ6件目を作ろうとすると止まる。件数には既定の3件も入る

### ステップ9 — 再生エンジンだけ

やること:

- iOS 側に `AVPlayer` を置く。Flutter の音声パッケージで置き換えない
- 再生、一時停止、シーク、15秒戻る／進む
- バックグラウンド再生
- ロック画面とコントロールセンターの Now Playing とリモートコマンド
- 前回エピソードの一時停止復元
- 音声機器の切断で止める
- 割り込みのあと、勝手に再開しない
- シーク中フラグと、古い時刻サンプルの破棄
- 終わりを1回だけ処理する
- 画面は、再生・停止・シークができる確認画面だけでよい

合格:

- 15秒戻るを押すと、表示と音が戻り、直後に元の時刻へ跳ね返らない
- 一時停止中のシークのあと、再生するとその位置から鳴る
- バックグラウンドでも再生が続く
- ロック画面の再生／停止が、アプリ内の状態と一致する
- この段階では番組追加も iCloud も作らない

### ステップ10 — 再生画面、ミニプレーヤー、次へ

やること:

- 再生画面。アートワーク、題、番組名、リピート、お気に入り、ダウンロード、スライダー、15秒、再生、次へ、概要
- 「接続待ち」「配信元が遅い」、止めたあとの案内
- File Provider 準備中の表示
- ミニプレーヤー
- iPad 横では右ペインに同じ再生画面を常時出す
- ランダム再生
- ランダムオフの次へ。同じ番組の隣
- 番組の最後で、自動再生オフなら停止。オンなら設定の選び方
- 再生オプションのうち、次へに効く設定の読み取り。設定画面本体はステップ12でよい
- 終了前に再生していたエピソードを、ミニプレーヤーに出す

合格:

- エピソードをタップすると再生が始まり、ミニプレーヤーまたは右ペインに出る
- ランダムオフでは、終了後も次へボタンも同じ番組の隣へ進む。別番組に飛ばない
- `publishedAt` が無いエピソードでも、一覧の隣へ進む
- 終わり際に、同じ末尾がもう一度鳴らない
- iPad 横で縦に戻しても再生が途切れない
- ミニプレーヤーと再生画面とリモートが、同じ位置・同じ再生状態を出す

### ステップ11 — 番組追加、検索、共有、Google AI、ローカルファイル

やること:

- アプリ内検索。今日の1本、ムード、検索語。国コードは表示言語の `itunesCountryCode`
- 検索同意が無いときは検索しない
- 番組プレビュー、関連番組、登録先フォルダ
- RSS の直接入力
- Google AI。画面を出しただけではクリップボードを読まない。「クリップボードを読み取る」のあとだけ読む。Google へ送る前に毎回確認する。RSS 取得の前にも確認する
- Safari などからの共有。開発中の URL scheme とペーストボード名は本番と分ける
- ローカルフォルダ登録とファイル登録。ファイルはコピーセず、ブックマークで元の場所から再生する経路を正とする。コピーする `importFiles` は、ステップ1で画面から到達すると確認できた場合だけ移植する
- FREE の番組4件目で止まる

合格:

- 検索から番組を登録できる
- RSS URL から番組を登録できる
- 同じ番組を二重登録しない
- 共有から取り込める
- ローカルフォルダを番組として登録し、エピソードを再生できる
- Google 送信の確認をキャンセルすると、Safari が開かない

### ステップ12 — 設定、ヘルプ、プラン、プライバシー、データ管理

やること:

- 言語、スタートアップ、使い方
- 日付形式、触覚（iPhone のみ）、操作音
- 再生オプション。シェイク秒数、再生済み、自動再生、除外番組
- データ管理。番組管理、書き出し、取り込み、フォルダ一括削除、購入時の状態へ戻す
- ヘルプとプライバシー説明。外部ポリシーへのリンク
- プラン画面の見た目
- DEBUG のプラン切り替え
- 開発者モードの7回タップと、ログ共有前の説明。ログの中身は、再生の記録が残る範囲で Swift 版に合わせる

この段階の購入処理は、画面と件数制限まででよい。StoreKit の本番接続はステップ14で行う。iCloud 画面は入口だけ置き、同期本体はステップ14。

合格:

- 設定変更がライブラリと再生に反映される
- 言語を変えると画面の文言が切り替わる
- 設定の選択操作で、不要なキーボードが出ない
- ヘルプからプライバシー説明へ行ける

### ステップ13 — ダウンロード、更新、シェイク、フィード

やること:

- エピソードのダウンロードと削除。再生時はダウンロード済みファイルを優先する
- 起動時、前面復帰時、利用中の定期更新。起動直後は間隔 0、前面は既存間隔、利用中ループは 900 秒待ち・最小間隔 600 秒。Swift 版の `FeedRefreshService` に合わせる
- 新着印
- シェイクで巻き戻し。秒数は設定値。入力中は巻き戻さない
- 通信待ちからの復帰。終わり以外では位置を保つ
- 配信元が遅いときは、読み込み直さずに待つ
- ローカルファイルが File Provider 上にあるときの準備表示

合格:

- ダウンロードしたエピソードを、機内モード相当でも再生できる
- シェイクで設定秒数だけ戻る
- 更新で新着エピソードが増える
- シェイクやスライダー操作で、入力欄以外のキーボードが出ない

### ステップ14 — iCloud、購入、共有拡張の仕上げ

やること:

- iCloud のキー値同期。Swift 版の `ICloudSyncManager` と同じキー、同じ JSON、同じ 1 MB 上限
- 起動・前面で受け、背面で送る。同期オフが既定
- 今すぐ同期、iCloud の全データ削除
- StoreKit の購入と復元
- 共有拡張。開発中は Bundle ID、URL scheme、ペーストボード名を本番と分ける
- 開発用 Bundle ID のままでは、Swift 版本番の iCloud キー値と混ざらないこと。キー値は Bundle ID に紐づく。本番へつなぐのは、置き換え出荷の判断後

合格:

- 同期オフが既定
- 購入前は FREE、復元できる
- 開発用の共有拡張が、開発用の本体だけを開く
- 同期データにダウンロード音声と画像が入っていない

### ステップ15 — 見た目の突き合わせ

やること:

- Swift 版と Flutter 版を、同じ画面で見比べる
- 対象は、スタートアップ、使い方、ライブラリ、検索、再生画面、ミニプレーヤー、番組追加、設定、再生オプション、ヘルプ、プラン、iPad 横の2ペイン
- ずれは Flutter 側を Swift 版に寄せる

合格:

- 主要画面で、色、カード、ヘッダー、ミニプレーヤー、再生画面、iPad の左右分割が Swift 版と同じ構成に見える
- 進捗ファイルに、見比べた画面と、残っている差分を書く
- 差分が残っている画面を、完成扱いにしない

## 10. やってはいけないこと

- ステップを飛ばして、再生や iCloud から作り始める
- Swift 版に無い画面、設定、アニメーションを足す
- ゾンビ機能を「将来使うかもしれない」として移植する
- 画面ごとに件数制限や次エピソード選択をコピーする
- Flutter の音声パッケージで Now Playing を作り直す
- アイコンを描き直す
- 開発中に Swift 版と同じ Bundle ID で実機へ入れる
- 確認していないステップを完了にする
- Swift 版のソースを、移植の都合で直す
- osmStroll の地図・スポット・カテゴリ・ダーツを持ち込む
- osmStroll の後半の見た目作り直しを、この移植の最初から適用する
- データベース初期化失敗で、利用者のライブラリを消す

## 11. 完了の定義

次をすべて満たしたとき、この指示の移植作業は完了とする。

- ステップ1から15まで、進捗ファイルに確認結果がある
- iPhone と iPad で、第8節のレイアウトが切り替わる
- Swift 版の JSON を取り込める
- ゾンビ機能が入っていない
- 第6節の共有処理が、画面ごとのコピーになっていない
- 再生の正が1系統で、ロック画面とアプリ内が一致する
- アイコンが原本の流用である
- 見た目の突き合わせで、未解決の差分が残っていない
