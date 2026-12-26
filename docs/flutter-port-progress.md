# osmPod Flutter 化 進捗

手順は `docs/flutter-port-instructions.md`。確認していない項目は「未確認」と書く。

| ステップ | 状態 |
|---|---|
| 1 読み取り確認 | 合格（2026-12-23） |
| 2 空のアプリとアイコン | 合格（2026-12-23、シミュレータのみ） |
| 3 色・文字・共通部品 | 合格（2026-12-23、シミュレータのみ） |
| 4 文言 | 合格（2026-12-23） |
| 5 データ層 | 合格（2026-12-23、シミュレータのみ） |
| 6 書き出しと取り込み | 合格（2026-12-23、シミュレータのみ） |
| 7 起動と骨格 | 合格（2026-12-23、シミュレータのみ） |
| 8 ライブラリ | 合格（2026-12-23、シミュレータのみ） |
| 9 再生エンジン | 合格（2026-12-23、シミュレータのみ） |
| 10 再生画面・ミニプレーヤー・次へ | 合格（2026-12-23、シミュレータのみ） |
| 11 番組追加・検索・共有・Google AI・ローカルファイル | 合格（2026-12-23、シミュレータのみ） |
| 12 設定・ヘルプ・プラン・プライバシー・データ管理 | 合格（2026-12-24、シミュレータのみ） |
| 13 ダウンロード・更新・シェイク・フィード | 合格（2026-12-24、シミュレータのみ） |
| 14 iCloud・購入・共有拡張 | 合格（2026-12-24、シミュレータのみ。iCloud の実際の同期は未確認） |
| 15 見た目の突き合わせ | 合格（2026-12-24、シミュレータのみ。残る違いは利用者の指示によるもの） |

---

## ステップ1 — 読み取り確認

実施日: 2026-12-23。Flutter プロジェクトはまだ作っていない（`flutter/` は存在しない）。Swift 版のソースは変更していない。

### 読んだもの

指示書第2節の表のうち、到達確認・再生・ローカルファイル・取り込み・アイコンに関わる箇所を読んだ:
`App/osmPodApp.swift`（起動順・復元・前面／背面処理）、`Views/Main/MainView.swift`（シート一覧・「…」メニュー・シェイク）、
`Services/AudioPlayerService.swift`（play / beginPlayback / resume / pause / seek / skipToNext / 終了 / 次選び / 割り込み / 経路変更 / 復元）、
`Services/NowPlayingSyncCoordinator.swift`、`Services/LocalFileImportService.swift`、`LocalFolderBookmarkStore.swift`、
`BookmarkedFilePlaybackPreparer.swift`、`Views/AddShow/AddShowView.swift`、`Services/LibraryImportExportService.swift`（取り込み・初期化）、
`Models/LibraryExportModels.swift`、`Models/ModelSorting.swift`、`Services/FavoriteFolderService.swift`、`SettingsView.swift` の開発者モード部分。
画面ごとの細部（文言・余白など）は、各ステップで該当 View を開いて読む。ここでは全部は精読していない。

### 移植する画面一覧（すべて呼び出し元を grep で確認済み）

| 画面 | Swift | 入口 |
|---|---|---|
| 検索同意（プライバシー、決定必須） | `PrivacyView(requiresDecision: true)` | 起動時 fullScreenCover（`privacy.searchConsent.version` 未決定時） |
| スタートアップ | `OsmStartupView` / `OsmStartupGate` / `PodStartupGate` / `OsmStartupBottomBar` | 起動、ライブラリ左端スワイプ |
| 使い方 | `OsmUsageView` | スタートアップの次（`showUsageScreen`） |
| ライブラリ | `MainView`、`GroupSectionView`、`SubfolderRowView`、`ExpandedEpisodeListSection`、`ShowRowView`、`EpisodeRowView`、`EpisodeListFloatingJumpBar`、`MoreActionsMenu`、`LibrarySortToolbarMenu`（`SortMenuSheetContainer`） | 本体 |
| 再生画面・ミニプレーヤー | `PlayerView`、`MiniPlayerView`、`CloudFilePreparationOverlay` | ミニプレーヤー / iPad 横右ペイン |
| フォルダ作成・編集 | `FolderEditView` | 「…」、行スワイプ |
| 番組追加 | `AddShowView`（アプリ内検索 `PodcastSearchView`、Google AI `PodcastDiscoveryAIView`、RSS 直接入力、ローカルファイル）、`PodcastShowPreviewSheet`、`CollapsibleFolderPickerRows`、`GroupSelectionRow` | 「…」→番組を追加 |
| 共有取り込み | `ShareImportSheet` | URL 起動 `osmpod://import-shared-shows` |
| エピソード検索・フォルダへ追加 | `EpisodeSearchView`、`EpisodeSearchRowView`、`ShowEpisodePickerView`、`AddEpisodeToGroupSheet` | 「…」→エピソードをフォルダへ追加、行メニュー |
| 設定 | `SettingsView`、`PlaybackOptionsView`、`ShakeRewindSettingsDetailView`、`AutoPlayExcludedShowsView`、`DataManagementGroupView` | 「…」→設定 |
| データ管理・番組管理 | `DataManagementView`、`ShowManagementView`、`ShowManagementRow`、`ShowDuplicateCandidateRow`、`FolderSelectionOutline` | 設定 |
| iCloud | `CloudSyncSettingsView` | 設定 |
| ヘルプ・プライバシー説明 | `HelpView`、`OsmStepList`、`OsmDisclosureRow`、`PrivacyView()` | 「…」→ヘルプ |
| プラン | `PlanManagementView` | 「…」→プラン管理 |
| 開発者モード・ログ共有 | `SettingsView` 最下部7回タップ → `DebugLogExporter.exportRecentLogs()` | 設定（Release でも有効） |
| シェイクで巻き戻し | `ShakeDetectView` → `seekBackward(by: shakeRewindSeconds, trigger: "shake")` | MainView 常駐 |

「…」メニューの項目は指示書第8節どおり7項目（番組情報を更新・番組を追加・フォルダを作成・エピソードをフォルダへ追加・設定・プラン管理・ヘルプ）を `MainView.swift` で確認した。

### 移植しない一覧（到達しないことを確認）

| 項目 | 確認結果 |
|---|---|
| `FolderDropBar`（と、その中だけで使う `FolderDropChip`） | `FolderDropBar(` の呼び出し 0 件。`FolderDropChip` は `FolderDropBar` 内だけ。どちらも移植しない |
| `AppLanguage.detectSystemLanguage()` | 定義のみ、呼び出し 0 件 |
| 旧テーマキー `osmPod.colorTheme` / `rowStyle` / `sceneCustom` / `sceneR/G/B` | 読み書きする箇所は無い。唯一の出現は「購入時の状態へ戻す」（`resetLibraryAndPreferences`）の削除キー列挙。指示書は「初期化時に消している」とあるが、実際は工場出荷リセット時の削除。Flutter では未使用キーなので扱わない |
| サンプル番組の投入 | `DefaultLibrarySeed.insertDefaultRootFoldersIfEmpty` は既定フォルダ3件だけ。呼び出しは `MainView` と `resetToFactory` |
| ホーム画面の FREE アイコン切り替え | `setAlternateIconName` の呼び出し 0 件 |
| Android 向けの作り込み | 指示どおり範囲外 |

### 到達するので移植対象に戻すもの

- **コピー型のローカルファイル取り込み `LocalFileImportService.importFiles`**: 番組追加 →「ローカルファイル」→ **「ファイルを個別に選択」**（`localFilesPickerButton`）ボタンから到達する（`AddShowView.handleFileImport`）。ステップ11 で移植対象とする。指示書第11ステップの「到達すると確認できた場合だけ移植する」の条件を満たす。
- 使い方画面・`showUsageScreen`、開発者モードとログ共有は、指示書どおり到達する。

### ローカルファイルの3経路（画面のどのボタンから呼ばれるか）

番組追加 →「ローカルファイル」の画面（`AddShowView.localFilesSection`）に、登録先フォルダの選択と、ボタンが2つある。

| ボタン | ピッカー | 呼ばれる処理 | 識別子 |
|---|---|---|---|
| 「フォルダを番組として登録」 | `.fileImporter([.folder, .audio], 複数可)` | フォルダ1つ → `registerFolder`（フォルダのブックマーク） | 番組 `localfolder://<key>`、エピソード `localfolder://<key>/<ファイル名>` |
| 同上 | 同上 | 音声ファイル1つ → `registerFolderFromFile`（親フォルダが列挙できればフォルダのブックマーク、できなければ下へ） | 同上 |
| 同上 | 同上 | 音声ファイル複数（または上の失敗時）→ `registerFolderFromFiles`（ファイルごとのブックマーク、コピーしない） | 番組 `localfile://show/<uuid>`、エピソード `localfile://<key>` |
| 「ファイルを個別に選択」 | `.fileImporter([.audio], 複数可)` | `importFiles`（アプリ内 `ApplicationSupport/LocalFileImports/` へコピー） | 番組 `local://imported-files`（1件に集約）、エピソード `local://<uuid>`、`downloadedAudioPath` にコピー先 |

- ブックマークは `ApplicationSupport/FolderBookmarks/<key>.bookmark`。
- 再生時の解決（`resolvePlaybackURL`）: ① `downloadedAudioPath` が存在すればそれ（`local://` もここ）② `localfile://<key>`（`show/` で始まるものは除外）/ `localfolder://<key>/<file>` をブックマークから解決し security-scoped アクセス開始 ③ それ以外は `audioURL` をそのまま URL に。
- `localfile://` / `localfolder://` は再生前に `BookmarkedFilePlaybackPreparer` で File Provider の実体取得を待ち、必要なときだけ準備中オーバーレイを出す（タイムアウト 120 秒）。
- 番組の更新・取り込みで `local://`・`localfile://`・`localfolder://` を RSS として扱わないこと（下の「食い違い」参照）。

### 再生の正

- 正は `AudioPlayerService` 1つ（`@Observable`）。`isPlaying` / `currentEpisode` / `currentTime` / `duration` / `isRepeatEnabled` / `isRandomModeEnabled` / `queueContext`。一覧向けの低頻度表示は `PlaybackChromeState` に分けている。
- `NowPlayingSyncCoordinator` は `AudioPlayerService` が唯一所有する。`MPNowPlayingSession(players:)` を AVPlayer ができるたびに作り直し（removePlayer は使わない）、`automaticallyPublishesNowPlayingInfo = false` で手動書き込み。rate は `didReachPlaybackEnd || !isPlaying || isNetworkStalled` なら 0。`defaultRate` も合わせる。iOS による上書き対策の再書き込み（reassert）あり。
- リモートコマンド: play → `resumePlayback(trigger:"remote")`、pause → `pausePlayback`（既に止まっていれば情報再同期とセッション解放）、skipForward/Backward 15 秒 → `seekForward/Backward`、位置変更 → `seek(to:)`。togglePlayPause は無効。next/previous コマンドは登録していない。
- アプリ内・ミニプレーヤー・リモート・シェイクは同じ `seekBackward` / `togglePlayPause` 等を呼ぶ（trigger 文字列だけ違う）。
- **シーク**: `applySeek` が表示値を先に目標へ更新 → `startTrackedSeek` で `seekGeneration` を進め `isSeeking=true`、`pendingSeekTarget` を置く。周期サンプルは `acceptsTimeSample` で、seek 中・目標から3秒超離れた古いサンプルを捨てる（完了から3秒で諦めて実時刻を受け入れる）。古い seek の完了は新しい seek のフラグを下ろさない。player が無いときは保存位置だけ更新。
- **終わり**: `onPlaybackEnded(generation:)` は `generation == playbackGeneration && !didReachPlaybackEnd` のときだけ1回処理。リピートなら0へ戻して続行。そうでなければ停止、`isPlayed=true`、位置0、`didReachPlaybackEnd=true`、stall 見張りとネットワーク復帰監視を止めてから次を選ぶ。終わりの15秒以内（`nearEndThreshold`）の stall/失敗は読み込み直さず終了として処理（末尾の再再生を防ぐ）。
- 再生開始時は `playbackGeneration` を進め、古いタイマー・duration 読み込みを捨てる。`lastPlayingEpisodeAudioURL` を保存し、起動時 `restoreLastEpisodeIfNeeded` で一時停止状態に復元（再生済みかつ位置0なら復元しない）。
- 割り込み: 開始時の `wasPlayingAtInterruption` と `.shouldResume` の両方が真のときだけ再開。手動 pause はこのフラグを下ろす。経路変更 `oldDeviceUnavailable` で停止、新デバイス接続では再開しない。
- stall: 15/20/30/45/60 秒の見張りで最大4回読み込み直し → 止めて `stalledGaveUp`。転送速度が必要ビットレート（不明時 64kbps）を大きく下回るときは `isSourceSlow` として読み込み直さず待ち、180 秒で `sourceTooSlow`。「接続待ち」表示は3秒続いてから。

### 次エピソードの選び方（`enqueueNextEpisode` と `skipToNextEpisode` は同じ優先順）

1. ランダムオン: 除外番組以外の全番組の、未再生かつ今のもの以外から無作為。無ければ停止。
2. ランダムオフ: `nextEpisodeToAutoPlay` = 今の番組の `sortedEpisodes`（`episodeOrderOption` と昇降順。日付が無いものは `distantFuture` 扱い、同日時は題名順）の**次の位置**から、`skipPlayedEpisodes` なら未再生のもの。再生した経路に関係なく同じ番組内。
3. 番組に次が無いときだけ `globalAutoPlayNextEpisode`。`autoPlayEnabled` がオフなら nil で停止。オンなら除外番組を外し、優先グループ（同番組の新着 → 他番組の新着 → 同番組の途中 → 他番組の途中 → 同番組の未再生 → 他番組の未再生 → 同番組の再生済み → 他番組の再生済み）ごとに `autoPlayOrder`（newest / oldest / random）で1件。
- `skipToNextEpisode` は今を再生済みにしない。停止中に押したら切り替えるだけで再生しない（クラウド準備中は再生扱い）。
- ランダムをオフにした瞬間、`queueContext` を今の番組にする。

### アイコンの見比べ

| ファイル | SHA-1 | 透過 | 絵柄 |
|---|---|---|---|
| `AppIcon.appiconset/appstore.png`（出荷） | 6e4db83f… | 無し | 青地・白のラジオ、右下に星2つ |
| `AppIcons/appstore.png` | 54141802… | 有り | ほぼ同じ構図だが別ファイル（地に質感、星が1つ）。使わない |
| `AppIconsFree/appstore.png` | 05d2387d… | 有り | 黒地・赤い「free」帯。使わない |

`AppImage.imageset` と `AppImageFree.imageset` は、60/120/180 の3枚とも **バイト単位で同一**。プランで画像名を切り替える処理は移植するが、現状は同じ絵が出る。

### 共有化の候補として見つけた Swift 側の重複

- `sortedEpisodes` が `Folder` 用と `Show` 用で2回書かれている（`ModelSorting.swift` 113 行・166 行）。Flutter では1つの並べ関数にする。
- 再生開始後の後処理（`isPlaying=true` → chrome 同期 → 保存開始 → Now Playing 更新 → reassert）が resume・割り込み復帰・リピートで繰り返されている。Flutter 側ではネイティブに残すので、ネイティブ側でも1関数にまとめる。
- `insertFolderBranch` / `upsertFolderBranch` / `resolveOrCreateFolder` に似た処理がある（取り込み用と同期用）。

### Swift の規則との食い違い・ステップ6までに決めること

1. **取り込みでフォルダが二重になる**: `importLibrary` は既存の同名フォルダに合流せず、`uniquifyFolderName` で「お気に入り (2)」のように別フォルダを作る（`isFavoriteRoot` も立たない）。番組は feedURL、エピソードは audioURL で二重にならない。iCloud 同期の `syncImport` は同名フォルダに合流（upsert）する。→ Flutter はまず Swift と同じ挙動にする方針。変えるかはステップ6で決める。
2. **ローカル番組を含む書き出しの取り込み**: `ensureShowRegistered` は `local://imported-files` などを RSS として取得しようとし、失敗すると例外で取り込み全体が止まる可能性がある（コード上の推測。未確認）。指示書は「識別子は落とさない」。ステップ6で Swift の実際の挙動を確かめて決める。
3. **データベースを開けないとき**: Swift の `ModelStoreBootstrap` はストアのファイルを消して作り直す。Flutter では消さない（指示書どおり）。案内はステップ5で決める。
4. 書き出しの version は `currentVersion = 2`。デコードは version を読むだけで、古い version を拒否・変換する分岐は無い。`orphanShowFeedURLs` 以降は省略可。日付は `.iso8601`（小数秒なし）。

### 確認したこと / 未確認のこと

- 確認: 上記の到達性（grep による呼び出し元の確認）、ローカル3経路のボタン対応、再生の終わり・次・シーク・Now Playing のコード上の流れ、アイコンのハッシュと見た目、Flutter プロジェクト未作成。
- 未確認: 実機・シミュレータでの Swift 版の動作確認はしていない（コードを読んだだけ）。上の「食い違い 2」は推測。

---

## ステップ2 — 空の Flutter アプリとアイコン

実施日: 2026-12-23。

### やったこと

- `flutter create --platforms ios -i swift --org com.osamushikubo osm_pod` で `flutter/osm_pod/` を作成（Flutter 3.50.1）。
- **注意**: `flutter create` は Runner の Bundle ID を Swift 版本番と同じ `com.osamushikubo.osmPod` で作った。すぐに `com.osamushikubo.osmPod.flutter`（テストは `.flutter.RunnerTests`）へ変更した。
- `IPHONEOS_DEPLOYMENT_TARGET` を 17.0 に（プロジェクト・ターゲットとも）。
- 向きと全画面は Swift 版と同じくビルド設定で持つ: Runner の Debug/Release/Profile に `GENERATE_INFOPLIST_FILE = YES`、`INFOPLIST_KEY_UIRequiresFullScreen = YES`、`INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone = UIInterfaceOrientationPortrait`、`INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad`（4方向）。ソースの `Runner/Info.plist` からはテンプレートの向きキー2つを削除した（二重にしない）。
- `Runner/Info.plist`: `CFBundleDisplayName = osmPod`、`UIUserInterfaceStyle = Light`、`UIBackgroundModes = [audio]`。
- アイコン: `Runner/Assets.xcassets/AppIcon.appiconset/` のテンプレート画像を全部消し、Swift 版の `AppIcon.appiconset/appstore.png` と `Contents.json` をそのままコピー（1024 単一、universal）。SHA-1 `6e4db83f…` が原本と一致。加工・透過追加なし。`flutter_launcher_icons` は使っていない（各サイズは Xcode の actool が原本から生成）。
- `lib/main.dart`: ブランド青 `#3D5993` の無地画面だけの `WidgetsApp`（Material を使わない）。見た目の部品はステップ3。

### 確認したこと

- `flutter analyze` 問題なし、`flutter test` 1件合格。
- `flutter build ios --simulator --debug` 成功。ビルド後 `Runner.app/Info.plist` を `plutil -p` で確認:
  `CFBundleIdentifier = com.osamushikubo.osmPod.flutter`、`CFBundleDisplayName = osmPod`、`MinimumOSVersion = 17.0`、`UIDeviceFamily = [1, 2]`、`UIRequiresFullScreen = true`、
  `UISupportedInterfaceOrientations~iphone = [Portrait]`、`~ipad = [Portrait, PortraitUpsideDown, LandscapeLeft, LandscapeRight]`、`UIBackgroundModes = [audio]`、`UIUserInterfaceStyle = Light`。
- iPhone 17 Pro シミュレータ（iOS 27.0）に入れて起動し、青の画面が出ることを確認。
- 同じシミュレータのホーム画面で、先に入っていた Swift 版 osmPod と Flutter 版 osmPod のアイコンが同じ絵柄で並ぶことをスクリーンショットで目視確認。

### 未確認のこと

- 実機での起動とホーム画面アイコン（実機は使っていない）。
- iPad シミュレータでの起動と実際の回転（Info.plist の値で確認したのみ）。
- ビルド後の `CFBundleName` が `Runner` になっている（ホーム画面の表示名は `CFBundleDisplayName` の osmPod）。出荷前に `PRODUCT_NAME` を揃えるかは置き換え出荷の判断時に決める。

---

## ステップ3 — 色、文字、共通部品

実施日: 2026-12-23。

### 状態管理の決定

`ChangeNotifier` 1系統にする（osmStroll の Flutter 版と同じ）。理由: Flutter 本体だけで足り、追加パッケージが要らない。Swift 版の `@Observable` のサービス（`AudioPlayerService`・`LanguageSettings`・`PlanStore` など）を1対1で置き換えやすい。再生の正はネイティブ側に1つ置き、Dart 側はその状態を購読する `ChangeNotifier` を1つだけ持つ（ステップ9）。この段階ではまだ状態を持つ部品は無い。

### やったこと

- `lib/theme/app_palette.dart`: 第3節の色を `AppPalette` に固定（Swift `AppPalette.swift` と同じ名前）。SwiftUI 標準色のうち Swift 版が使うもの（`secondarySystemFill`・`.secondary`・`.quaternary`・`Divider`・メニューの暗幕 黒 26%）も定数にした。
- `lib/theme/app_text.dart`・`system_font.dart`・`ios/Runner/SystemFontChannel.swift`: osmStroll と同じ方式。英数字は `.AppleSystemUIFont`（SF）、日本語は端末の UI 用ヒラギノをチャンネルで読み出して使う。書体は同梱しない。チャンネル名は `osm_pod/system_font`。
- `lib/widgets/sf_symbol.dart`・`ios/Runner/SfSymbolChannel.swift`: SF Symbols を端末に描かせて表示（Material アイコンは使わない）。チャンネル名は `osm_pod/sf_symbol`。2つの Swift ファイルは xcodeproj（Ruby gem）で Runner ターゲットに追加。
- 共通部品（`lib/widgets/`）:
  - `folder_card.dart`: `OsmFolderCard`（角丸 12・`cardFill`・`cardBorder` 1pt・左右 16）、`OsmFolderHeaderRow`（余白 横16 縦12、サムネイル 44、題 subheadline semibold、新着の点、途中の黄色い点、開閉の山形、左のオレンジ帯 幅3 上下4）、`OsmCardDivider`。
  - `thumbnail.dart`: 44pt・角丸 6・`secondarySystemFill` の代わり記号。アートワーク読み込みとキャッシュはまだ（ステップ8で、再生画面と共有のキャッシュとして足す）。
  - `scene_header.dart`: `SceneHeaderButton`（36×36 白、無効・オフは白の濃さを下げる）、`SceneNavBar`（右にボタン、下に常に出る検索欄）、`SceneSearchField`。
  - `more_menu.dart`: `showMoreMenu`。暗幕 黒26%、ボタン下 6pt・右端 12pt 揃え、4列、40pt のボタン（角丸 10・枠 `cardBorder`）、10pt の2行ラベル、`cardFill` の角丸 12 と影。外側タップで閉じる。開く前にキーボードを閉じる。
  - `sheet_close_button.dart`: `xmark` の閉じるボタン。**Swift 版では位置が画面ごとに違う**（番組追加・フォルダ編集は左上 `.topBarLeading`、プラン管理は右上 `.confirmationAction`、設定とヘルプには閉じるボタンが無い）。指示書第6節の「シート右上の閉じるボタン」は Swift 版と食い違うので、Swift 版を正として、置き場所は画面側で決める部品にした。
  - `mini_player_frame.dart`: 角丸 14、内側 横16 縦10、外側 横12、影。中身はステップ10。
  - `subpage.dart`: `OsmSubpageScaffold`（背景 `#F2F2F7`、題は中央）、`OsmSettingsSection`／`OsmSettingsRow`（クリームの行、区切り線 `cardBorder`、見出し・注記は `textOnSubpageSecondary`）。
  - `status_bar.dart`: `SceneStatusBar`（白）／`SubpageStatusBar`（黒）。`AnnotatedRegion` なので、最前面の画面の指定が効き、閉じると下の画面の指定に戻る。
  - `keyboard.dart`（`dismissKeyboard`）、`tap_area.dart`（押すと薄くなる plain ボタン）。
- `lib/screens/component_gallery.dart`: 部品の見本画面。ライブラリ風（青、ヘッダー、検索、カード3枚、ミニプレーヤー枠）と、「…」→設定で開く設定風シート。確認用に `--dart-define=GALLERY_OPEN=menu|settings|settings_close` で自動で開ける（見本専用。見本画面はステップ7で本物の骨格に置き換える）。
- アプリは `CupertinoApp`（ライト固定、`primaryColor` は `#007AFF`）。Flutter 3.50 で `package:flutter/cupertino.dart` が非推奨になったため、osmStroll と同じく `cupertino_ui` パッケージを追加。Material は使っていない。

### 寸法の根拠

同じシミュレータ（iPhone 17 Pro / iOS 27.0）に入っていた Swift 版を、起動引数 `-showStartupScreen <false/> -showUsageScreen <false/>`（引数ドメイン。端末の設定は書き換えない）で起動し、ライブラリ画面を撮って測った:
ヘッダーボタンの中心間隔 58pt・右端から 22pt、検索欄は左右 16pt・高さ約 44pt の長円（塗り約 `#4E6FB4`、縁約 `#729CF3`、案内文字約 `#99B9FE`、虫眼鏡は白）、フォルダカードは高さ約 67pt・間隔 16pt。
無効の「次へ」の色が白 40%、オフのランダムが白 55% であることも画素で一致を確認。
※ 途中で `osmpod://open` の URL 起動も試したが、シミュレータに「"osmPod" で開きますか？」が出て、タップする手段が無かった（この Xcode には Simulator.app が無く、画面操作ができない）。シミュレータを再起動して消した。

### 確認したこと（iPhone 17 Pro シミュレータ、iOS 27.0）

- 見本画面のスクリーンショットを画素で測定: 背景 `(61,89,147)` = `#3D5993`（Swift 版と同値）、カード `(255,250,242)` = `#FFFAF2`、左帯 `(255,153,51)` = `#FF9933`、設定シートの背景 `(242,242,247)` = `#F2F2F7`、設定の行 `#FFFAF2`。
- Swift 版ライブラリと並べて、ヘッダー・検索欄・カードの位置と大きさが揃っていることを目視確認。
- 「…」メニューが「…」の下・右端揃えで、暗幕付きで出る。
- ステータスバー: ライブラリでは白、設定シートでは黒、シートを閉じたあと白に戻る（`settings_close` で開いて2秒後に閉じ、閉じたあとを撮影）。
- iPad Air 11-inch (M4) シミュレータでも見本画面が同じ配色・部品で出る。
- `flutter analyze` 問題なし、`flutter test` 合格。Material の紫や標準カードは出ていない。

### 未確認のこと

- 「…」メニュー・設定画面・ミニプレーヤーの Swift 版の実画面との見比べ（Swift 版でそこまで画面を進める操作ができなかった）。コードの数値どおりに作っただけ。ステップ15で見比べる。
- iOS 27 の Form の角丸（26 としている）・行の高さ（52）・見出しの文字の扱い（大文字化しない）。推定値。ステップ15で見比べる。
- 検索欄のガラスの質感は近似色。
- 実機での書体・記号の出方。

---

## ステップ4 — 文言

実施日: 2026-12-23。

### やったこと

- `tool/import_strings.py`: Swift の `Services/LocalizedStrings.swift` と `PrivacyText`（`SettingsView.swift`）を読み、`t(ja, en, vi)` だけの項目と、`t(...)` だけを返す関数を `lib/l10n/app_strings.g.dart` へ写す。Swift 側の名前をそのまま使う（`ascending_on` なども）。Swift を直したら `python3 -I tool/import_strings.py` で作り直す。
  - 写した数: LocalizedStrings 313（うち関数 23）、PrivacyText 14（`text` 以外の全関数）。
  - 中に処理がある7件は `lib/l10n/app_strings.dart` に手で写した: `resolvedEpisodeTitle`、`showManagementRegisteredAt`、`localFilesImportedCount`、`discoverRSSFetchConfirmMessage`、`discoverWithAIQuery`、`sendToGoogleConfirmMessage`、`purchaseProductNotFound`。
  - 設定の選択肢の表示名（`AutoPlayOrder` と `HapticIntensity` の `displayName`、`AppSettings.swift`）も手で写した。
- **未使用文言は写さない**: Swift の他のファイルから `.名前` で参照されず、文言どうしの参照も無い項目を除外した（20件）:
  retry, randomModeLabel, playbackOptionsFooter, dataManagementGroupFooter, dateFormatFooter, showManagementDuplicateNotice, searchByShowName, discoverShows, discoverAdvancedSection, discoverAdvancedFooter, discoverWithAI, useThisURL, showNamePlaceholder, registering, foldersAndSubfolders, feedback, feedbackFooter, deleteShowConfirm, playbackSettings, librarySettings
  抜き取りで `librarySettings`・`discoverWithAI` を grep し、`LocalizedStrings.swift` の外に参照が無いことを確認した。`retry` も外に5件出るが、すべてログの中の英単語で、文言の参照ではない。
- `lib/l10n/app_language.dart`: `AppLanguage`（保存値 `ja`/`en`/`vi`、表示名、旗、ロケール、iTunes の国コード）。既定は `en`。`detectSystemLanguage` は作らない。
- `lib/settings/language_settings.dart`: `LanguageSettings`（`ChangeNotifier`）。キー `appLanguage`（Swift 版と同じ）、未保存なら `en` を保存。端末言語より設定を優先（端末言語は見ない）。保存は `shared_preferences`（iOS は NSUserDefaults）。
- `lib/state/notifier_scope.dart`: `NotifierScope<T>`（`InheritedNotifier`）。状態の受け渡しはこれ1つ。
- `lib/l10n/date_display.dart`: 設定 `dateFormat`（`yyyy/MM/dd` 既定、`dd/MM/yyyy`）と、Swift `compactDisplayString` と同じ年月日の出し方。
- 見本画面の文言（検索欄、ヘッダーのラベル、「…」メニュー、既定フォルダ名、設定見本）を文言表から引くようにした。設定見本の言語の行を押すと次の言語へ切り替わる（本物の選択 UI はステップ12）。確認用に `--dart-define=GALLERY_LANG=ja|en|vi`。
- 追加パッケージ: `shared_preferences`、`intl`（日付のロケール書式）、開発用 `shared_preferences_platform_interface`（テストのメモリ上の保存）。

### Swift と指示書の食い違い

- 既定フォルダ「学習」の日本語は、Swift 版では **「学習用」**（`defaultFolderStudy`）。Swift を正として「学習用」にした（英 For Study、越 Học tập）。

### 確認したこと

- `flutter test` 7件合格: 未保存なら `en` を保存／言語変更が `appLanguage` に保存され次の読み込みで戻る／知らない値は既定に戻る／3言語で同じ項目（`settings` など）が Swift と同じ文言／手で写した関数の結果／日付形式／見本画面の文言が言語切り替えに追従。
- シミュレータ（iPhone 17 Pro）: 日本語で「…」メニュー（番組情報を更新・番組を追加・フォルダを作成・エピソード追加・設定・プラン管理・ヘルプ）とフォルダ名（お気に入り・あとで聴く・学習用）が Swift 版の文言どおりに出る。ベトナム語で設定見本が出る。言語指定なしで起動し直すと、前回保存したベトナム語のまま出る。
- `flutter analyze` 問題なし。

### 未確認のこと

- Swift 版の実画面と、全画面の文言を並べて見比べたわけではない（文言は生成で一致させているが、画面ごとの使い分けは各ステップで画面を作るときに確認する）。
- `showManagementRegisteredAt` のベトナム語の日付は intl の `yMMMd` で、iOS の `.medium` と細部（「thg」の表記など）が一致するか未確認。

---

## ステップ5 — データ層

実施日: 2026-12-23。

### やったこと

- 保存先: `sqflite`（端末内の SQLite）。ファイルは Application Support の `osm_pod_library.sqlite`。SwiftData のストアは読まない（指示書7のとおり。既存データは、ステップ6の JSON 取り込みで移す）。
- `lib/data/library_database.dart`: テーブル `shows` / `episodes` / `folders` / `folder_shows` / `folder_episodes` / `favorite_folder_pins`。`feed_url` と `audio_url` は一意。削除の連鎖は Swift の関係に合わせた（番組を消すとエピソード、フォルダを消すと子フォルダとピン。つながりは両側から消える）。
- `lib/data/models.dart`: `Show` / `Episode` / `Folder` / `FavoriteFolderPin`。項目は Swift のモデルと同じ名前。
- `lib/data/library_store.dart`（`LibraryStore`、`ChangeNotifier`）: ライブラリの正。読み込み・追加・保存・削除・つながり・ピン・既定フォルダの投入。画面から SQL を書かない。
  - `addShow`: 同じ feedURL があれば作らず、フォルダへのつながりだけ足す（Swift `PodcastShowRegistration.register`）。新規のときだけ FREE の上限を見る。
  - `insertEpisodes`: audioURL が既にあるもの（他番組のものも）は入れない。
  - `deleteFolder`: 消えるお気に入りフォルダが持っていたピンの先は ⭐️ を外す（Swift `removePinsInvolving`）。
  - `seedDefaultFoldersIfEmpty`: フォルダが0件のときだけ、表示言語の既定名で お気に入り（`star`、`isFavoriteRoot`）・あとで聴く（`clock`）・学習用（`book.closed`）を順序 0,1,2 で作る。
  - `isFavoriteLibrarySection`: ルートで、フラグか3言語の既定名（移行用）。
- 共有関数:
  - `lib/data/feed_url.dart`（`FeedURL`）: 重複判定。Swift と同じく前後の空白を除いた完全一致。大文字小文字・末尾 `/` は正規化しない（Swift と同じ結果にするため）。
  - `lib/data/plan_limits.dart`（`PlanLimits`、`PlanLimitExceeded`）: FREE 番組3件・フォルダ5件、商品 ID。件数は「いまの総数」（既定フォルダ・子フォルダも数える。Swift と同じ）。
  - `lib/data/local_audio_url.dart`（`LocalAudioRef` / `LocalAudioURL`）: `local://`・`localfile://`・`localfolder://key/name` の判定と、ローカル番組の feedURL 判定。実ファイルの解決（ブックマーク）はステップ9・11。
- 設定:
  - `lib/settings/app_settings.dart`: `AppSettings`（Swift `AppSettings` の全キー。既定値も同じ。`manual` → `name`、シェイク 0 以下 → 15、範囲 5〜180 に丸める、日時は 1970 年起点の秒）。`StartupSettings`（`showStartupScreen` / `showUsageScreen` 既定 true、スタートアップをオフにすると使い方もオフ）。`SearchConsent`（`privacy.searchConsent.version`、±版番号）。
  - `lib/settings/plan_store.dart`: `PlanStore`（キー `osmPod_plan`、`free` / `paid`）。StoreKit はステップ14。
  - フォルダの開閉の記憶（`folderExpansionStates` / `folderExpandedShows`）は、Swift では辞書だが `shared_preferences` が辞書を持てないため、同じキーに JSON 文字列で保存する。Swift 版の端末内設定は引き継がない（別 Bundle ID のため、そもそも共有しない）ので互換の問題は無い。
- 確認画面 `lib/screens/data_check_screen.dart`（`--dart-define=HOME=data`）。フォルダ名・番組名・エピソード題を出す。`DATA_ACTION=add_sample` で見本番組を入れる。ステップ7で骨格に置き換える。

### データベースを開けないとき（決定）

- Swift 版はストアを消して作り直し、それも失敗するとメモリ上で起動する。Flutter 版は **消さない・作り直さない・メモリ上で起動しない**。
- `LibraryDatabase.open` は失敗を `LibraryOpenException` にして投げるだけ。起動処理はライブラリを持たずに `LibraryOpenErrorScreen` を出す（「ライブラリを開けませんでした。データは消していません。アプリを終了して開き直してください。続く場合は、端末の空き容量を確認してください。」と原因の文字列）。
- 文言は今は日本語だけの仮。ステップ7で3言語にし、画面の形を決める（書き出しへの誘導を出すかもそこで決める）。

### 状態管理（決定）

- `ChangeNotifier` 1系統と、受け渡しの `NotifierScope<T>`（`InheritedNotifier`）。osmStroll の Flutter 版と同じ。理由: 追加パッケージが要らず、`LibraryStore`・設定・プラン・（ステップ9の）再生状態をそれぞれ1つの正として持たせやすい。画面ごとに別のやり方を混ぜない。

### 確認したこと

- `flutter test` 16件合格（ステップ5で9件追加。テストは `sqflite_common_ffi` で本物の SQLite ファイルを使う）:
  - 閉じて開き直しても、フォルダ・番組・エピソードの位置と長さと再生済み・子フォルダ・フォルダ直下のエピソード・ピン・⭐️ が残る
  - 既定フォルダ3件は0件のときだけ（英語で名前・アイコン・`isFavoriteRoot` を確認。既存1件なら入らない）
  - 同じ feedURL（前後の空白違い）は1件のまま、フォルダのつながりだけ増える。同じ audioURL のエピソードも二重にならない
  - FREE の上限（フォルダ6件目、番組4件目で `PlanLimitExceeded`。上限でも登録済み番組の再登録はできる。有料なら超えられる）
  - 削除の連鎖とピン先の ⭐️ 解除が、開き直しても保たれる
  - 壊れたファイルを開くと `LibraryOpenException` になり、ファイルが同じ中身で残る
  - お気に入りの識別、ローカル URL の判定、設定の既定値・古い値の読み替え・保存キー
- シミュレータ（iPhone 17 Pro）:
  - 新しい状態から `add_sample` 付きで2回起動 → 既定フォルダ3件（お気に入り・あとで聴く・学習用）と番組1件・エピソード2件。`sqlite3` で中身を見ても番組は1行。
  - 見本を入れない版を入れ直して起動 → 同じ内容が出る（終了して開き直しても残る）。
  - データベースを乱数で上書きして起動 → エラー画面が出て、終了後もファイルのハッシュが同じ（消えず、作り直されない）。元に戻して起動すると、ライブラリがまた出る。
- `flutter analyze` 問題なし。

### 未確認のこと

- 実機。
- 大きなライブラリ（数千エピソード）での読み込み時間。今は起動時に全件をメモリへ読む。遅ければステップ8で見直す。
- データベースの版を上げるときの移行（今は version 1 だけ）。

---

## ステップ6 — 書き出しと取り込み

実施日: 2026-12-23。

### やったこと

- `lib/data/library_export.dart`: `OsmPodLibraryExport` version 2 の読み書き。必須・省略可は Swift の `Codable` と同じ（`orphanShowFeedURLs`・`showAssignments`・`episodeStates`・`settings`・`settings.hidePlayedEpisodes` だけ省略可）。版番号は見ない（Swift も見ない）。キーを並べて字下げ。日時は `2026-12-23T09:48:00Z` の形（小数秒を書かない）。読むときは小数秒も受ける。ファイル名は Swift と同じ `osmPod-<日時の : を ->.json`。
- `lib/data/feed_parser.dart`: Swift `FeedParserService` の移植（`xml` パッケージ、名前空間を解決し、要素ごとに文字を区切る同じ規則）。日付は Swift の5形式と同じものを受ける。取得は `http`（http/https 以外は invalidURL）。番組追加・更新もこれを使う。
- `lib/data/library_sorting.dart`: Swift `ModelSorting` の並び（フォルダ内番組・エピソード・子フォルダ）。書き出し・ライブラリ・次のエピソードで共有する。
- `lib/data/library_transfer.dart`: `buildExport`（選んだフォルダ・番組から。親子を両方選んでも枝は親1本、枝に含まれない番組は所属なし／割り当てへ、状態のあるエピソードだけ）、`importLibrary`、`applySettings`。部分書き出しの画面（`DataManagementView` の選択 UI）はステップ12で作り、ここの `buildExport` を呼ぶ。
- 確認画面に `DATA_ACTION=import`（Documents の `import.json`）と `DATA_ACTION=export`（全部を Documents へ）を足した。

### Swift との違い・決めたこと（ステップ1の「食い違い」の決着）

1. **フォルダの二重化**: Swift と同じにした（同じ階層に同名があれば「名前 (2)」の別フォルダ。`isFavoriteRoot` は立てない）。iCloud 同期の合流（upsert）はステップ14。
2. **ローカル番組**: Swift はコードを読むと `local://` などを RSS として取りに行き、`invalidURL` で取り込み全体が止まる（`parse` が http/https 以外を投げ、`ensureShowRegistered` がそのまま投げる）。Flutter はフィードを取らず、識別子だけの番組を作る（題は `local://imported-files` なら「ローカルファイル」、ほかは「無題の番組」。エピソードは作らない＝再生できない）。書き出し直しても識別子は残る。
3. **フィード取得の失敗**: Swift は途中まで書いたまま止まる。Flutter は書き込む前に必要なフィードを全部取り、1件でも失敗したら何も書かずに止める（`LibraryImportFeedException`、どのフィードかを出す）。
4. **FREE の上限**: Swift と同じく、当たったところまでを残して止まる。既定フォルダ3件があるので、FREE の新規インストールへ Swift 版の書き出し（フォルダ3件）を取り込むと、フォルダ5件目の次で止まる。移行の案内はステップ12で決める。
5. **`showAssignments.pathFromRoot`**: Swift の書き出しはルートの名前を落としている（`folderPathNames` の `dropFirst`）のに、取り込みはルートから辿る。そのため Swift どうしでも、ルート直下の番組は「最初のルート」へ、2段目以降は別のルートへ入る。Flutter の書き出しはルートを含めて書く（Swift の取り込みも同じ規則で正しく読める）。Swift の書き出しを Flutter で読むときは Swift と同じ解釈（ずれも同じ）。
6. **書き出しの並び**: Swift はフォルダと番組を取得順（順不同）で書く。Flutter はライブラリの表示順で書く。取り込み側はどちらも配列の順に `sortOrder` を振り直すので、形式は変わらない。
7. **並べ替えの名前比較**: Swift の `localizedCaseInsensitiveCompare` の代わりに、大文字小文字を無視した文字コード順。日本語の並びが完全に一致するかは未確認。

### 確認したこと

- Swift 版の実物の型での読み書き: Swift の `Models/LibraryExportModels.swift` を（書き換えずに）スクラッチ領域の小さなプログラムと一緒に `swiftc` でビルドし、Swift の `JSONEncoder`（`prettyPrinted, sortedKeys, iso8601`、Swift 版と同じ設定）で作った書き出しを `test/fixtures/swift_export_v2.json` に置いた。逆に、Flutter の書き出しを Swift の `JSONDecoder(.iso8601)` で読めることを確かめた（`settings` あり・なしの両方）。
- `flutter test` 24件合格（ステップ6で8件追加）: RSS の読み方（itunes:image 優先、CDATA、itunes:summary、episode 番号、音声の無い item を捨てる、5形式の日付、題なし・壊れた XML の失敗）／Swift の書き出しの取り込み（階層・番組・フォルダ直下エピソード・状態・設定、同じフィードを2回取らない、2回取り込んでも番組とエピソードは増えない）／フィード失敗で何も書かない／FREE 上限／Flutter の書き出し→別ライブラリへの取り込みで同じ構成／部分書き出し（親子選択・番組だけ・設定なし）／必須項目なしを拒む。
- シミュレータ（iPhone 17 Pro、有料プランの状態）: 手元の 127.0.0.1:8765 で fixtures の RSS を配り、Swift の書き出しを Documents に置いて取り込み → フォルダ8件（お気に入り (2)／英語、あとで聴く (2)、勉強／数学）、番組4件（RSS 2件はエピソード付き、ローカル2件は識別子だけ）、状態2件、設定（言語・シェイク30秒・並び・触覚・操作音・スキップ）が入った。続けて全部を書き出し → そのファイルを Swift の型で読めた（ローカル識別子・状態・設定が欠けない）。見本なしで起動し直しても残る。

### 未確認のこと

- 実機、実在のポッドキャストのフィード（今回は手元のフィードだけ）。
- Swift 版アプリ本体で書き出したファイル（型とエンコーダは同じものを使ったが、アプリの書き出し操作は通していない）。
- Flutter の http は https と、ループバックの http だけ通る想定（Swift 版も ATS の例外が無いので http のフィードは取れない）。http のフィードでの挙動は未確認。

---

## 利用者からの追加指示（2026-12-23、ステップ6の途中で受けた）

> osmStrollのようにアプリ全体の見た目をワクワクするようにしといて。あと、フォルダ作成→番組登録の動線がまどろっこしいのよ。もっと簡単にポンポンっとできるようにしといて。

- 指示書の「見た目は Swift 版に合わせる」より、この指示を優先する（利用者の最新の指示のため）。ステップの順番は変えない。
- **見た目**: osmStroll の Flutter 版の作り（`AppColors`、`OsmSurface`＝白い超楕円の面に細い縁と淡い影、`GradientBadge`＝濃淡のある丸に白い記号、`FrostedPanel`＝ぼかした帯、紺の文字 `#1B3A4B`、地 `#F5F7FA`）を参考に、osmPod のブランド色 `#3D5993` を軸にして、ステップ7の骨格を作るときに色と共通部品（ステップ3の部品）を作り直す。アイコンは既存の `appstore.png` のまま。ステップ15の「見た目の突き合わせ」は、Swift 版ではなくこの新しい見た目との突き合わせにする。
- **フォルダ作成→番組登録**: ステップ8（ライブラリ）と11（番組追加）で、少ない手数で済む動線にする。案: フォルダのカードから直接「番組を追加」を開く（登録先フォルダが入った状態）、番組追加の画面の中でフォルダを新規作成して、そのまま登録できる、登録後に画面を閉じずに続けて追加できる。具体案はステップ8で画面を作るときに決めて、ここに書く。

---

## ステップ7 — 起動と骨格（新しい見た目）

実施日: 2026-12-23。

### 見た目の作り直し（利用者の指示による。ステップ3の部品を置き換え）

- `lib/theme/app_palette.dart`: osmStroll と同じ作り（地 `#F5F7FA`、白い面、縁 `#E3E8EE`、紺の文字 `#1B3A4B`、補助 `#5F6B73`）。アクセントはブランド青 `#3D5993`。ライブラリ上部とスタートアップは、ブランド青の濃淡の帯（`hero`）。フォルダの記号ごとに色（お気に入り＝橙、あとで聴く＝藍、学習用＝青緑、ほか青）。新着は緑、途中は黄の光る点。
- 共通部品: `osm_surface.dart`（`OsmSurface` 白い超楕円の面と淡い影、`GradientBadge` 濃淡の角丸に白い記号、`StatusDot`）、`folder_card.dart`（白いカード、記号バッジ、開閉の矢印が回る）、`scene_header.dart`（下の角が丸い青い帯に大きな題「osmPod」、白の半透明の丸ボタン、半透明の検索欄）、`more_menu.dart`（白い面に、項目ごとの色のバッジ）、`mini_player_frame.dart`（ぼかした白い板、角丸20、影）、`subpage.dart`（白いグループ・太い紺の見出し・`OsmPrimaryButton`）、`anchored_menu.dart`（ボタンの下に出す選択肢）、`sheet_close_button.dart`（灰色の丸の ×）。
- 見本画面 `component_gallery.dart` は役目を終えたので消した（本物の画面に置き換え）。

### やったこと

- 起動順（`lib/screens/root_screen.dart`）: 検索同意が未決定なら全画面のプライバシー画面を一番上に重ねる → `StartupGate`（スタートアップ → 使い方 → 本体。本体は下で動かしたまま）。
- `lib/screens/privacy_screen.dart`: Swift `PrivacyView` の移植（同意必須のときは閉じられず、下に「同意する」「同意しない」）。画面に直接書かれていた本文15件は、文言の生成スクリプトに足して Swift から写す（`_GeneratedPrivacyViewText`）。外部リンクは iOS の `UIApplication.open`（`osm_pod/link` の `open`）。
- `lib/screens/startup_screen.dart`: スタートアップ（アイコン `appstore.png`、アプリ名、説明 `helpIntro`、右上の旗で言語を選ぶ、「次回から表示しない」、はじめる）と使い方（`helpTAiTitle`、`usageCopyBody`、図 `chrome_ai_copy_button`、ホーム画面へ）。Swift と同じ規則: スタートアップで「次回から表示しない」を付けると使い方もオフ。ただし今回の行き先は押す前の値で決める。
- URL での起動: `ios/Runner/LinkChannel.swift`（osmStroll と同じ作り）。URL を受けたら、その回はスタートアップと使い方を出さない。開発中の scheme は `osmpod-flutter`（ビルド設定 `OSM_URL_SCHEME`、本番は `osmpod`）。受けた URL の中身（共有の取り込み）はステップ11・14。
- 左端スワイプ: ライブラリの左端 20pt から右へ 60pt 以上（または速く）スワイプすると、スタートアップの設定がオンのときだけ戻る（使い方がオンなら使い方へ）。シートやプッシュの下では効かない。
- `lib/screens/library_screen.dart`: 1カラムのライブラリの骨格（上の帯、ルートフォルダのカード、開閉の記憶、子フォルダと番組の行、空のときの案内）。ヘッダーの「次へ」「並び替え」はまだ押せない（ステップ8・10）。ランダムは設定を切り替える。「…」の7項目は、まだ中身の無いシートを開く。
- 2ペイン（`AppLayout`）: **iPad の判定は端末の種類（`UIDevice.userInterfaceIdiom`、`ios/Runner/DeviceChannel.swift`）、横向きは窓の幅 > 高さ**（Swift `MainView.isLandscapeSplit` と同じ）。右ペインの幅は窓の幅の 40% と 420 の小さい方。2ペインではミニプレーヤーを出さない。右は何も再生していなければ案内（`playerPaneEmptyTitle` / `Description`）。
  - 最初は窓の短い辺で iPad を判定したが、iPadOS 26 以降（シミュレータ iOS 27.2）は `UIRequiresFullScreen` があってもアプリが窓で開き、窓が小さいと iPad と判定できなかった。Swift と同じく端末で判定するよう直した。
- 前回のエピソードの復元の準備: `lib/playback/now_playing.dart`（`NowPlaying`）。起動時に `lastPlayingEpisodeAudioURL` のエピソードを一時停止のまま今のエピソードにする。ミニプレーヤーと右ペインに題が出る。音声の読み込みと位置合わせはステップ9。
- データベースを開けないときの画面を3言語にした（`libraryOpenFailedTitle` / `Body`、Flutter 版で足した文言）。
- 確認用の起動指定（開発中だけ）: `STARTUP_PHASE=usage`（使い方から）、`FORCE_ORIENTATION=landscape|portrait`（シミュレータを手で回せないため）。

### 確認したこと

- `flutter test` 37件合格（ステップ7で12件）: 同意未決定 → プライバシー → スタートアップ → 使い方 → ライブラリ／拒否でも先へ進む／「次回から表示しない」で今回は使い方、次回はどちらも出ない／使い方だけオフ／URL 起動では出さない／左端スワイプで戻る・スタートアップがオフなら戻らない／iPhone は1カラムでミニプレーヤー／iPad 横は右 420（狭い窓では 40%）でミニプレーヤーなし・何も無ければ案内／iPad 縦長の窓・iPad 縦は2ペインにしない／iPhone の横長は2ペインにしない／iPad の小さな横長の窓は2ペイン。
- シミュレータ iPhone 17 Pro（iOS 27.0）: 入れ直した直後にプライバシー画面が先に出る（ステータスバー黒）。同意済みにするとスタートアップ（青の濃淡、白い文字、ステータスバー白）。使い方の図が出る。前回のエピソードがあるとライブラリの下にミニプレーヤー。
- シミュレータ iPad Air 11-inch (M4)（iOS 27.2、アプリは窓で開く）: 横長の窓で左ライブラリ・右再生、ミニプレーヤーなし。縦長の窓で1カラムとミニプレーヤー。初回はプライバシー画面が先に出る。

### 未確認のこと

- 実機。シミュレータを手で操作できない（Simulator.app が無い）ので、画面でのタップ・左端スワイプ・言語の旗メニュー・回転中の再生の継続は、ウィジェットテストだけで確かめた。回転は起動時の向きの指定で代えた。
- iPadOS の窓を全画面にしたときの横向き（`UIRequiresFullScreen` が効かない件は、Swift 版も同じはず。未確認）。
- 「…」の各画面とヘッダーの「次へ」「並び替え」はステップ8〜12。

---

## ステップ8 — ライブラリ

実施日: 2026-12-23。

### やったこと

- データの操作は `lib/data/library_actions.dart`（`LibraryStore` の拡張）に集めた。画面はここの関数だけを呼ぶ。
  - お気に入り（Swift `FavoriteFolderService`）: お気に入りフォルダの確保（古い名前のフォルダには印を付けて使う。FREE で作れなければ最初のルート）、子フォルダの⭐️でショートカット、エピソードの⭐️でお気に入りフォルダへ出し入れ。
  - ルートの上下移動（`sortOrder` を詰め直す）。子フォルダは名前か日付で並ぶので、Swift と同じく動かせるのはルートだけ。
  - ドラッグの移動（番組は元のフォルダから出して入れる。フォルダ直下の回は移動、番組の回の一覧からは追加だけ）。
  - 再生済み／未再生（長押し）、新着の印を消す、再生済みを隠す設定の反映、フォルダの道筋、代表画像。
  - 新着（🟢）と途中（🟡）は、エピソードの印から毎回数える。Swift は番組とフォルダに写しを持って同期していたが、写しと同期処理は持たない。
  - 検索: 題・概要・番組名を、大文字小文字を区別せずに。並びは新しい順。
- 全番組の更新 `lib/data/library_refresh.dart`（`LibraryRefresher`）。「…」メニューと引っ張って更新が同じものを使う。同時に2回は走らせない（後から呼んだ側は同じ結果を待つ）。Dart の Future は取り消されないので、インジケータが消えても最後まで走る（Swift は回避の工夫が要った）。題は残し、画像だけフィードの最新にする。ローカル番組は飛ばす。
- アートワーク `lib/widgets/artwork.dart`（`ArtworkCache` と `ArtworkImage`）。メモリ（200件・40MB）と端末の Caches に持つ。http は https に直す（Swift と同じ）。表示の大きさだけを引数にし、一覧と再生画面（ミニプレーヤーと右ペイン）が同じものを使う。ステップ3の仮の `thumbnail.dart` は消した。
- 押したときの手応え `lib/widgets/feedback.dart`（`provideFeedback`）。触覚は設定がオンのときだけ、iPad では出さない。操作音は設定のステップで足す。
- 画面:
  - `lib/screens/library_screen.dart`: 上の帯（ランダム、並び替え、「…」。「次へ」はステップ9までは押せない）、検索（打つたびに絞り込む。0件なら「検索をクリア」）、フォルダのカード、引っ張って更新（終わると件数）、長い一覧のジャンプ、左端スワイプ。
  - `lib/screens/library/folder_section.dart`: ルートのカード、子フォルダ（既定で閉じる、⭐️）、お気に入りの中のショートカット、番組の行（画像・題・URL、🟢🟡、開閉）、エピソードの一覧。見出しへの落とし先、行のスワイプ（編集・削除）、長押しメニュー（ルートの上下、子フォルダ作成／番組は「エピソード一覧」「フォルダから外す」）。開閉の記憶は Swift と同じキー（フォルダの道筋｜作成時刻）。
  - `lib/screens/library/episode_row.dart`: 話数付きの題、日付、再生位置、⭐️、再生済み（青）・途中（黄）。押すと今のエピソードになり、行が淡く色づき題がアクセント色になる。長押しで持ち上げ、動かさずに離すと「再生済み／未再生」。
  - `lib/screens/library/drag_item.dart`: 長押しで持ち上げ、動かせばドラッグ、動かさずに離せばメニュー（iOS の長押しと同じ手ざわり）。
  - `lib/screens/library/sort_panel.dart`: 子フォルダとエピソードの、日付／名前と昇順。
  - `lib/screens/folder_edit_sheet.dart`（作成・編集・子フォルダ。名前、親、16個の記号。決定はキーボードの完了でも）、`lib/screens/add_to_folder_sheet.dart`（入れるフォルダを選ぶ）、`lib/screens/episode_picker_sheet.dart`（ライブラリ全体から探す「フォルダに追加」と、番組の「エピソード一覧」を1つで）。
  - 共通: `lib/widgets/swipe_actions.dart`（行の左スワイプ）、`lib/widgets/sheet.dart`（シートを開く、右上の決定ボタン、OK だけの警告）、`lib/state/episode_jump.dart`（ジャンプの対象）。
- 2ペインの準備: `NowPlaying.select` を入口にした。エピソードを押すと右ペイン（画像・題・番組名）とミニプレーヤーが切り替わる。鳴らすのはステップ9でここへつなぐ。
- 「…」メニュー: 番組の更新、フォルダを作成、フォルダに追加は動く。番組を追加（ステップ11）・設定・プラン・ヘルプ（ステップ12）は、まだ中身の無いシート。

### Swift と違えたところ（理由つき）

- 「フォルダから外す」: Swift は他のフォルダに入っていても番組ごと消していた。名前どおりこのフォルダから外し、どのフォルダにも残らないときだけ番組を消す（一覧から見えない番組を残さない）。
- 番組の回の一覧で、左スワイプの削除を出さない。Swift はここで「フォルダから外す」を呼ぶが、その回はフォルダに直接入っていないので何も起きなかった。
- エピソードもドラッグでフォルダへ入れられる（指示書の項目。Swift は番組だけ）。
- ジャンプに「再生中へ」を足した（指示書の「フォルダ内の再生中エピソードへのジャンプ」。Swift は先頭と末尾だけ）。今のエピソードがその一覧にあるときだけ出る。
- 検索は確定を待たずに打つたびに絞る（メモリ上の検索なので軽い）。
- 並び替えは iPhone でもボタンの下に出す（Swift の iPhone はシート）。見た目は新しい見た目に合わせた（色の濃淡バッジ、白いカード）。

### 確認したこと

- `flutter analyze` 問題なし。`flutter test` 70件合格（ステップ8で33件）。テストのアプリの組み立ては `test/support/app_harness.dart` にまとめた。
  - 合格条件: ルートは `sortOrder` 順（画面とデータ）／子フォルダの既定は名前の昇順・エピソードの既定は日付の昇順（画面とデータ）／検索が題・概要・番組名に効く（画面とデータ）／2ペインでエピソードを押すと右が切り替わり、行が選択の色になる・別の回を押すと移る／FREE でフォルダ6件目は作らずに案内（既定3件を数える。子フォルダも数える。画面とデータ）。
  - そのほか: 並び替えで名前の降順／フォルダ作成と、長押しからの子フォルダ作成（キーボードの完了で決定）／番組を長押しで別フォルダへドラッグ／動かさずに離すとメニュー／左スワイプでフォルダから外す／子フォルダの⭐️でお気に入りにショートカット／長押しで再生済み・再生済みを隠す設定／10件以上で先頭・末尾・再生中へのジャンプ（末尾へ実際にスクロール、閉じると消える）／引っ張って更新で件数が出る／「フォルダに追加」で探して選んで入れる／更新が同時に1回だけ走り、呼んだ側を待たずに最後まで終わる／新着・途中の印が親フォルダへ伝わる／お気に入りの出し入れ／移動と外す。
- シミュレータ（手で操作できないので、データを取り込み・設定を書いてから起動して見た）:
  - iPhone 17 Pro: 3番組・21回・8フォルダのライブラリ（取り込みで作成）。カード、開いた番組の回（日付・再生位置・🔵🟡）、今の回の行の色、ミニプレーヤー、ジャンプ（3つのボタン）が出る。
  - iPad Air 11-inch (M4) 横: 左ライブラリ・右に選んだ回（題・番組名）、行の色、ミニプレーヤーなし。

### 未確認のこと

- 実機、シミュレータでのタップ・ドラッグ・スワイプ・引っ張って更新（ウィジェットテストだけ）。
- 画像の表示（取り込んだフィードが手元のサーバーの http で、https に直すと読めないため、記号の代わりが出るところまで）。
- ドラッグ中に一覧の端で自動スクロールしない（見えている見出しへだけ落とせる）。
- 番組を追加する画面と、フォルダ→番組登録を短くする動線は、ステップ11で行う（利用者の追加指示）。フォルダのカードから、そのフォルダを入れた状態で番組を追加できるようにする予定。

## ステップ9 — 再生エンジン

実施日: 2026-12-23。

### やったこと

- 再生の正は iOS 側の `ios/Runner/PlayerEngine.swift` だけ。AVPlayer・オーディオセッション・Now Playing（`MPNowPlayingSession`）・リモートコマンドをここで持つ。Flutter の音声パッケージは使っていない。Swift 版 `AudioPlayerService` と `NowPlayingSyncCoordinator` の再生まわりを移した。
  - 命令は `osm_pod/player`（load / play / pause / toggle / seek / skip / stop）。状態は `osm_pod/player/events` で、`state`（再生中か・位置・長さ・きっかけ）、1回だけの `ended`、`failed` を送る。イベントにはエピソードの audioURL を付け、Flutter は別エピソードの遅れた知らせを捨てる。
  - シーク: seek ごとに世代を増やし、完了まで周期サンプルで時刻を上書きしない。完了後も実時刻が目標の±3秒に入るまで（最大3秒）古いサンプルを捨てる（作業D の15秒戻る跳ね返り対策）。15秒戻る／進むの基準は表示中の時刻なので、連打すると前の目標から積み上がる。一時停止中の seek も AVPlayer を動かしておくので、再生するとその位置から鳴る。
  - 終わり: 再生ごとの世代と「終わった」印で1回だけ処理する。末尾15秒以内で読み込みに失敗したら、読み込み直して末尾をもう一度鳴らさず、終わりとして扱う（作業B）。次のエピソードへ進むのはステップ10（作業C）。
  - 止まっているのに AVPlayer が鳴り出したら止め直す。CC / ロック画面には `isPlaying` を書き、0→1 の変化と数回の書き直しで、システムの上書きに負けないようにした。止めたらセッションを手放す。
  - 音声機器が外れたら止める。割り込み（通話・Siri など）は止めて、終わっても再開しない（`shouldResume` でも）。指示書どおりで、Swift 版は `shouldResume` のときだけ再開していた。
  - Now Playing のアートワークは、エピソードか番組の画像を https で読む。無ければアプリの色の波形。
- Flutter 側 `lib/playback/now_playing.dart`（`NowPlaying`）は写しと保存だけ。
  - エピソードを押すと保存位置から鳴る。今のエピソードを押すと一時停止／再生（Swift の行のタップと同じ）。
  - 再生位置は `time`（`ValueNotifier`）で別に知らせ、一覧の行が毎秒描き直されないようにした。
  - 位置の保存: 再生中は10秒ごと、止まったとき・終わったとき・アプリが前面を離れるときはすぐ。バックグラウンドでは止まったときだけ書く（Swift と同じ考え）。
  - 前回のエピソードは、保存位置で一時停止のまま読み込む（セッションは取らない）。最後まで聴いて続きの無い回は戻さず、記録を消す。
  - 再生できる場所: コピー済みのローカルファイル → ネットの URL。ブックマーク経由のローカルファイル（`localfile://` / `localfolder://`）は、この版ではまだ開けないので鳴らさず「再生できませんでした」を出す（ステップ11のローカルファイルで扱う）。
  - 命令の口は `lib/playback/player_engine.dart`（`PlayerEngine`）。アプリは `ChannelPlayerEngine`、テストは `test/support/fake_player_engine.dart`。
- 確認画面: `lib/screens/player_controls.dart`（位置のスライダー、経過と残り、15秒戻る・再生／一時停止・15秒進む）を、右ペインと再生シートに置いた。ミニプレーヤーの ▶︎ も再生と一時停止を切り替える。作り込みはステップ10。
- 読み上げ用の文言を足した（再生、一時停止、15秒戻る、15秒進む、再生位置、再生できませんでした。3言語）。
- `TapArea` を読み上げで1つの項目にまとめないようにした。ミニプレーヤーの ▶︎ が行全体に吸収され、VoiceOver で押せなかった。
- 番組追加・iCloud は作っていない。

### 確認したこと

- `flutter analyze` 問題なし。`flutter test` 85件合格（ステップ9で15件）。続けて6回流して全部合格。
  - エピソードを押すと保存位置から鳴り、前回の記録と新着の印が変わる／もう一度押すと一時停止し、位置がすぐ保存される／15秒戻るは表示がすぐ戻り、連打で積み上がる／先頭・末尾で止まる／一時停止中に seek してから再生するとその位置から／前回の回を一時停止で戻す・続きの無い回は戻さない／終わりで再生済みにして位置を0へ／前のエピソードの遅れた知らせを捨てる／割り込み・機器の切断で止まったまま・位置を保存／ロック画面の再生・停止がアプリの状態になる／開けないローカルファイル／再生できる場所の判定／画面の確認ボタンとミニプレーヤーの ▶︎。
- シミュレータ（iPhone 17 Pro）。手で操作できないので、確認用の起動オプション `--dart-define=PLAYER_CHECK_URL=<音声>`（`lib/playback/player_check.dart`）で、ボタンと同じ命令とロック画面と同じ処理を順に送った。毎回、アプリの状態・AVPlayer の実時刻・ロック画面へ書いた値を記録した。音声は手元で作った5分の AAC を、範囲指定に応じる手元のサーバーから流した。
  - 15秒戻る: 19.5秒 → 直後に AVPlayer 4.2秒・表示 4.0秒、4秒後に 8.2秒。元の時刻へ跳ね返らない。ロック画面の15秒戻るを2回続けても、0秒で止まり、その後も戻らない。
  - 一時停止中に120秒へ seek: AVPlayer 120.0秒・止まったまま。再生して3秒後に 122.9秒。
  - ロック画面の停止: アプリ・エンジン・AVPlayer（rate 0）・ロック画面（rate 0、paused）がそろう。セッションを手放す。ロック画面の再生でも同じくそろう（rate 1、playing）。
  - バックグラウンド（設定アプリを前に出した）: 50秒のあいだ AVPlayer が10秒ごとに10秒進み、再生中のまま。前面に戻すとアプリの表示が実時刻に追いつき、ミニプレーヤーが ⏸ になっている。
  - 再生中にアプリを終了して開き直す: 最後に保存した212秒で、一時停止のまま戻る（AVPlayer も212秒で止まっていて、セッションは取らない）。

### 未確認のこと

- 本物のロック画面とコントロールセンターの表示とボタン。シミュレータでは押せないので、同じ処理をアプリから呼び、書いた値を読んで確かめたところまで。
- 実際の音。シミュレータの音は聴いていない。位置は AVPlayer の実時刻で確かめた。
- イヤホン・Bluetooth の切断と、通話などの割り込み（シミュレータで起こせない。テストは知らせを受けたあとの扱いだけ）。
- 実機、本物の配信元、長時間の再生、通信が途切れたときの立て直し（Swift の読み込み直し・配信元が遅いときの扱いは、まだ移していない。指示書のステップ9の項目に無いため）。
- 回転中も再生が続くか。

## ステップ10 — 再生画面、ミニプレーヤー、次へ

実施日: 2026-12-23。

### やったこと

- 再生画面 `lib/screens/player_screen.dart`（`PlayerPane`）。新しい見た目で、影つきの大きなアートワーク、題、番組名、リピートとお気に入りの丸いボタン、位置のスライダー（経過と長さ）、15秒戻る・再生／一時停止・15秒進む・次へ、概要（HTML を外して白いカードに）。シートでは右上に閉じるボタン。iPad 横は右ペインに同じ画面を常時出す（何も無ければ案内）。ステップ9の仮の確認画面（`player_controls.dart`）は消した。
- ミニプレーヤー（`MiniPlayer`）。画像、題、番組名、15秒戻る・再生／一時停止・15秒進む。押すと再生シート。
- 「接続待ち」「配信元が遅い」「読み込めずに止めた」を、再生画面は長い文で、ミニプレーヤーは番組名の代わりに短い文で出す（濃いオレンジ）。
- iOS 側の再生エンジンに、Swift 版の読み込みの見張りを移した。待ちが3秒続いたら「接続待ち」。音が出ないまま 15・20・30・45・60 秒たつごとに、同じ位置から読み込み直す（4回まで）。届いた速さが必要な速さの8割未満なら「配信元が遅い」として読み込み直さずに待ち、3分で止める。失敗した読み込みは、通信が戻ったら同じ位置から読み込み直す。末尾15秒以内の詰まり・失敗は、読み込み直さずに終わりとして1回だけ処理する（作業B）。
- 次のエピソード `lib/playback/next_episode.dart`。終わったときと「次へ」ボタン（再生画面とヘッダー）で同じ関数を使う（作業C）。
  - ランダム再生オフ: 今の番組の中で、ライブラリの並び（並べ方と昇順／降順）の隣。再生した経路（フォルダ・検索・復元）に関係なく、別の番組には飛ばない。日付の無い回も並びの位置で決める。再生済みを飛ばす設定は同じ番組の中で効く。
  - その番組に次が無いとき: 設定「別のエピソードを自動再生する」がオフなら止まる。オンなら設定の選び方（新着 → 途中 → 未再生 → 再生済み、新しい順／古い順／ランダム、自動再生から外した番組は除く）。
  - ランダム再生オン: 全番組の未再生からランダム（外した番組は除く）。
  - 「次へ」は今の回を再生済みにしない。止まっているときは切り替えるだけで鳴らさない。
  - 次を決めるのはライブラリを持つ Flutter 側。iOS 側は終わったあと、次の読み込みか「次が無い」が届くまで（最長10秒）オーディオセッションを手放さず、アプリも止めさせない（バックグラウンドで続けて鳴らすため）。
- リピート（終わったら同じ回を最初から）。Swift と同じく、アプリを閉じると戻る。
- 再生オプションのうち「次へ」に効く設定（自動再生、選び方、外した番組、再生済みを飛ばす、ランダム）は、設定の値を読むだけ。設定画面はステップ12。
- 前回のエピソードは、ステップ9のとおり起動時に一時停止で読み込み、ミニプレーヤー（iPad 横は右ペイン）に出る。
- ついでに直したこと:
  - 長い一覧のジャンプボタンが、ホームインジケータの分だけ下がり、ミニプレーヤーの下に半分隠れていた。
  - iPhone の幅で再生位置が長くなると（「12:34 / 30:00」など）、エピソード行の日付の行がはみ出していた。折り返すようにした。

### やっていないこと（理由つき）

- ダウンロードボタン: ダウンロードそのものがステップ13なので、そこで足す。今は再生画面に出していない。
- File Provider の準備中の表示: ブックマーク経由のローカルファイル（Dropbox など）を開く処理がステップ11なので、そこで足す。今はその種類のファイルを鳴らさず「再生できませんでした」と出す。

### 確認したこと

- `flutter analyze` 問題なし。`flutter test` 104件合格（ステップ10で19件）。続けて3回流して全部合格。
  - 合格条件: エピソードを押すと鳴り、ミニプレーヤー（iPhone）・右ペイン（iPad 横）に出る／ランダムオフでは、終わったあとも「次へ」も同じ番組の隣へ。別の番組の新着があっても飛ばない／日付の無い回へも並びの隣で進む／番組の最後で自動再生オフなら止まる・オンなら設定の選び方／iPad の横 → 縦 → 横で、右ペインとミニプレーヤーが入れ替わり、再生は止まらず命令も出ない／ミニプレーヤーと再生画面が同じ位置・同じ状態で、ロック画面で止めると両方が ▶︎ になる。
  - そのほか: 再生済みを飛ばす／降順の隣／ランダムは今の回と再生済みを選ばない／外した番組を選ばない／次へは再生済みにしない・止まっていれば鳴らさない／リピート／接続待ち・配信元が遅い・止めた理由の表示／リピートとお気に入りのボタン／ヘッダーの次へは何も無ければ押せない／概要の HTML。
- シミュレータ（手で操作できないので、ステップ9と同じ確認用の起動オプションで命令を送った。`PLAYER_CHECK_MODE=step10` と `rotate`）。音声は手元で作った40秒の AAC を3本と、わざと遅く送る経路を用意した。
  - iPhone 17 Pro:
    - A1 を末尾6秒前から: 終わりは1回だけ。読み込み直しは一度も起きず、同じ番組の A2 が0秒から鳴った。別の番組の新着 B1 へは行かず、A1 は再生済みになった。
    - 次へで A2 → A3（日付なし）。A2 は再生済みにならない。A3（番組の最後）で次へを押しても何も起きない。
    - A3 が終わると止まり、セッションを手放した（自動再生オフ）。
    - 遅い配信元: 5秒で「接続待ち」、20秒で「配信元が遅い」。ロック画面は止まっている表示（rate 0）。その間、読み込み直しは無し。
    - どの時点でも、アプリの位置と状態・エンジンの位置と状態・ロック画面に書いた題・状態がそろっていた。
    - ミニプレーヤーの画面（題、番組名、15秒戻る、⏸、15秒進む）を目で確かめた。
  - iPad Air 11-inch (M4): iPadOS 26 ではアプリが窓で開くため、向きを変えると端末ではなく窓の形が変わる。窓が縦長（ミニプレーヤー）から横長（右ペインの再生画面）に変わるのを確かめた。その間も再生は止まらず（0:16 → 0:23）、読み込み直しも無かった。右ペインの再生画面を目で確かめた。

### 未確認のこと

- iPad で横長から縦長へ戻す向き（シミュレータでは窓が戻らなかった。ウィジェットテストでは確かめた。再生エンジンは画面の組み方を知らないので、組み方が変わっても命令は出ない）。実機での回転。
- 本物のロック画面・コントロールセンター、実際の音、実機、本物の配信元。
- 配信元が遅いまま3分で止める・読み込み直しを4回して止める、の実際の流れ（テストは知らせを受けたあとの表示まで）。通信が切れて戻ったときの読み込み直し（シミュレータで通信を切れない）。
- バックグラウンドで終わったときに次の回へ進むか（前面では確かめた）。
- 再生画面のシートを開いた見た目（シミュレータで押せないので、ウィジェットテストまで）。

## ステップ11 — 番組追加、検索、共有、Google AI、ローカルファイル

実施日: 2026-12-23。

### 「フォルダ作成 → 番組登録」をポンポンできるようにした（利用者の依頼）

- 1つの「番組を追加」画面に、上から「登録先フォルダ」→「追加方法」（アプリ内で探す／Google AIで探す／RSSを直接入力／ファイルを読み込む の2×2）→ 選んだ方法の中身、を並べた。登録先はどの方法でも共通で、1回選べば続けて何件でも同じフォルダへ入る。
- 登録先の並びの先頭に「新しいフォルダ」。その場でフォルダを作ると、そのまま登録先になる（ライブラリへ戻らなくてよい）。
- ライブラリの各フォルダの見出しに ＋（長押しメニューにも「このフォルダに番組を追加」）。押すとそのフォルダが登録先の状態で開く。
- 検索結果の行の右に ＋。プレビューを開かずに1回で追加できる（追加済みは ✓）。行を押せば従来どおりプレビュー。
- 追加しても画面を閉じず、「〜を〜に追加しました」と下に短く出す。続けて次の番組を探せる。
- 「…」メニューの「番組を追加」はそのまま残した（登録先は最初のフォルダ）。

### やったこと

- アプリ内検索 `lib/data/podcast_search.dart`、`lib/screens/add_show/search_tab.dart`: 今日の1本（人気番組50件から、登録済みを除いてランダム。「別の番組」で引き直し）、ムード（言語ごとの検索語）、検索語、国コードは表示言語の `itunesCountryCode`。検索の同意が無いときは iTunes に一切問い合わせず、同意の画面を開くボタンを出す。
- 番組プレビュー `show_preview_sheet.dart`: 画像、題、作者、ジャンル、最新エピソード、関連番組（ジャンルと作者で検索、6件、自分と登録済みを除く。押すとその番組のプレビューへ）、下に登録先と「この番組を追加」。読んだフィードをそのまま登録に使い、取り直さない。
- 登録 `lib/data/show_registration.dart`（共有関数。検索・プレビュー・RSS・Google AI・共有が全部これを通る）: フィード URL が登録済みなら取り直さずにフォルダへ結ぶだけ（二重登録しない）。新しければ最初の50件で作る。http/https で host のある URL だけ受ける。FREE の4件目は作らず知らせる。
- RSS を直接入力 `rss_tab.dart`: URL と、任意で題・画像 URL。
- Google AI `google_ai_tab.dart`: 話題を入れて「Google AIで検索する」→ 毎回送信の確認 → 送るときだけ Safari で Google の AI モードを開く。「クリップボードから読み取る」を押したときだけクリップボードを読み、URL を取り出し、RSS を取りに行く前にもう一度確認する。1件を RSS 入力欄へ送る道もある。画面を出しただけではクリップボードを読まない。
- 複数の URL の取り込み `feed_url_batch.dart`（Google AI と共有で共通）: 各 URL のプレビューを読み、選んで一括追加。途中で失敗したものは理由を出す。
- 共有: Flutter の iOS プロジェクトに共有拡張 `osmPodShare`（`com.osamushikubo.osmPod.flutter.share`）を足した。Swift 版の拡張と同じく、URL と本文中の URL を集めて名前付きペーストボードに置く。開発版は scheme `osmpod-flutter`、ペーストボード `com.osamushikubo.osmPod.flutter.shareImport`（ビルド設定 `OSM_URL_SCHEME`・`OSM_SHARE_PASTEBOARD` から Info.plist 経由で読む。本番値は `osmpod`・`com.osamushikubo.osmPod.shareImport` にする）。本体は `ios/Runner/ShareInboxChannel.swift` で読んで空にし、`share_import_sheet.dart` を出す。
- ローカルファイル `ios/Runner/LocalFilesChannel.swift`、`lib/data/local_files.dart`、`local_files_tab.dart`:
  - 「フォルダを番組として登録」: フォルダ（または中の音声1つ、Dropbox などはファイル全部）を選ぶ。ブックマークを Application Support/FolderBookmarks に保存し、コピーせず元の場所から再生する（Swift と同じ）。フォルダ名が番組名、音声以外のファイルは入れない。
  - 「ファイルを個別に選択」: アプリ内へコピーして「読み込んだファイル」の番組に入れる（Swift `importFiles`。ステップ1で画面から届くと確認済み）。
  - 再生時はブックマークを解決し、Dropbox など File Provider のファイルは先に取り寄せる（最長120秒）。その間、どの画面の上にも「ファイルを準備中」と進み具合を出す（`lib/widgets/cloud_preparation_overlay.dart`、Swift `CloudFilePreparationOverlay`。ステップ10から持ち越した分）。失敗したら再生画面に理由（時間切れ／読めない）を出す。
  - アプリの外のファイルは、AVPlayer に少し溜めてから鳴らさせる（`automaticallyWaitsToMinimizeStalling`）。
- 確認用に、iOS の UI テスト `ios/RunnerUITests/AddShowUITests.swift`（XCUITest）を足した。アプリを `--dart-define=UI_TEST=true` で作ると、読み上げ用の木を常に作り、テストから画面の部品が見える（通常のビルドでは何もしない）。

### Swift との違い・決めたこと

- 上の「ポンポン」の流れ（追加後も閉じない、登録先を共通にした、フォルダの ＋、その場で新しいフォルダ、検索結果の ＋）。
- URL の取り出しで、全角の括弧・句読点を URL に含めない（Swift は「（https://…）」の「）」まで URL にしていた）。host の無い URL は捨てる。
- 複数件の取り込みで一部が失敗したとき、Swift は黙って飛ばすが、Flutter は失敗した件と理由を出す。
- 共有の受け取り: iOS は共有拡張から本体を開かせない（Swift 版も `extensionContext.open` で同じく開かない）。Swift は画面が出たときに置かれた URL を見るので、アプリが裏で開いたままだと次に起動し直すまで出なかった。Flutter は起動時に加えて、アプリが前に戻るたびに見る。
- 検索の同意が無いときの画面から、同意の画面を直接開けるようにした。
- 再生の正は1系統のまま（ローカルファイルも同じ iOS の再生エンジンで鳴らす）。

### ついでに直したこと（ステップ8の不具合）

- アートワークが初めて読むときに表示されなかった。読み終わったあとの片付けが自分自身の完了を待ってしまい、いつまでも終わらなかった（`whenComplete(() => _inFlight.remove(key))` が取り除いた Future を返していた）。画像は保存されるので、2回目に開いたときだけ出ていた。ステップ8の確認では手元の http のフィードで画像が無く、気づけなかった。テスト `test/artwork_test.dart` を足した。
- 「ファイルを読み込む」の札が「読み込\nむ」と折れていた。空白の無い名前（日本語）は1行に縮めて収める。

### 確認したこと

- `flutter analyze` 問題なし。`flutter test` 139件合格（ステップ11で35件）。
  - データ: URL の取り出し、共有の受け取り（合図の URL・前に戻ったとき）、同意が無いと iTunes に問い合わせない、国コード、人気番組、今日の1本、登録（50件、二重登録しない・フォルダへ結ぶだけ、題と画像の上書き、だめな URL、FREE の4件目）、ローカル登録（フォルダ・ファイル・コピー・失敗時にブックマークを消す）、ローカル再生（解決・取り寄せ・失敗・再生できない）。
  - 画面: 検索の ＋ で追加して閉じずに続ける、ムード、プレビュー（関連番組へ移る）、フォルダの ＋ から RSS で追加・二重登録しない・だめな URL、新しいフォルダが登録先になる、同意なし、FREE、Google の送信確認のキャンセルとして送る、クリップボードは押したときだけ読む・RSS 取得前に確認、RSS 入力欄へ送る、共有からの取り込み、ローカルフォルダの登録と再生、音声が無いとき、取り寄せ中の表示と済んだら再生、取り寄せ失敗の理由。
- シミュレータ（iPhone 17 Pro、iOS 27.0）。XCUITest で実際に押した。アプリを入れ直して空のライブラリから流し、5本とも合格。
  - 検索から登録できる: 本物の iTunes で「英語」を検索し、結果の ＋ を押すと「〜を「学習用」に追加しました」が出て、画面は閉じなかった。データベースに番組1件・29回分、フォルダは学習用。
  - RSS URL から登録できる・二重登録しない: 「あとで聴く」の ＋ から開き、手元のサーバーの RSS を入れて追加。同じ URL をもう一度入れても、番組はデータベースに1件のまま。
  - Google 送信の確認でキャンセルすると Safari が開かない: キャンセル後、osmPod が前面のまま、Safari は起動していない。続けて「送信する」を押すと Safari が前面になった。
  - 共有から取り込める: Safari でフィードの URL を開き、ページメニュー →「共有」→ osmPod（開発版）。osmPod に切り替えると「共有から取り込む」が出て、追加できた（データベースに番組が入った）。
  - ローカルフォルダを番組として登録し、エピソードを再生できる: ファイル App の「このiPhone内」に置いた「講義11」（音声2つとメモ.txt）をフォルダごと選ぶと、音声2つだけの番組になった。1本目を再生すると時刻が進み（0:11）、一時停止で位置が保存された。再起動後もブックマークから前回の回を一時停止で戻せた。
  - 画面を目で確かめた: 番組を追加（今日の1本・ムード・検索）、番組プレビュー（関連番組の画像）、ファイルを読み込む。

### 未確認のこと

- 本物の Dropbox・iCloud Drive のファイルの取り寄せ（シミュレータにクラウドのファイル提供元が無い）。取り寄せ中の表示と失敗の理由はウィジェットテストまで。
- 共有拡張から本体が自動で開くこと（iOS の制限で開かない。Swift 版も同じ）。利用者が osmPod に切り替えたときに出ることを確かめた。
- Safari 以外のアプリからの共有、本文に URL を含む共有（Apple Podcasts のページなど）。
- 実機、FREE の4件目をシミュレータで（ウィジェットテストまで）、英語・ベトナム語表示での見た目。
- クリップボードの読み取りで iOS が出す「ペーストを許可」の確認（シミュレータでは押していない）。

### 気をつけること

- シミュレータには Swift 版（本番）の osmPod も入っていて、共有先に「osmPod」が2つ並ぶ。確認中に一度、本番の拡張を押し、本番のペーストボードに確認用の URL（手元のフィード）が置かれた。そのシミュレータで Swift 版を開くと取り込み画面に出る。実機・本番のデータには触れていない。
- UI テストは手元のサーバー（127.0.0.1:8766）と `UI_TEST=true` のビルドを前提にしている。普段の `flutter test` には含まれない。

## ステップ12 — 設定・ヘルプ・プラン・プライバシー・データ管理（合格、2026-12-24、シミュレータのみ）

### 作ったもの

- 設定（`lib/screens/settings/settings_sheet.dart`）。シートの中で次の画面へ進める（`SheetPages` / `SheetPage`、最初の画面は ×、進んだ先は戻る）。
  - 言語（✓ の行。押すとその場で全画面の文言が変わり、保存される）。
  - 案内: スタートアップ・使い方。スタートアップをオフにすると使い方もオフになり、押せなくなる。
  - 表示と操作（開閉）: 日付の形（横並び）、触覚と強さ（iPhone のみ。iPad には出さない）、操作音と音量（動かし終えたら1回鳴らす）。
  - 再生とデータ（開閉）: 再生オプション、データ管理のまとまり。
  - 開発者モード: 最下部の見えない 40pt を7回でオン・オフ（読み上げには出さない）。オンの間だけ「再生ログを共有」が出て、押すと毎回ログの中身の説明を見せてから共有する。
  - 選ぶ操作はすべて ✓ の行・切り替え・横並び・増減で、キーボードは出ない。切り替えの行は題を押しても切り替わる。
- 再生オプション（`playback_options_page.dart`）: シェイクの秒数（5〜180、5秒刻み、端で止まる。Swift は別画面だったが増減1行なので同じ画面に置いた）、再生済みのスキップ・非表示、別のエピソードを自動再生・選び方・外す番組（重複があるときは番組管理への入口と案内）。シェイクで戻る動きそのものはステップ13。
- データ管理（`data_management_page.dart`）: 番組管理、選んだフォルダ・番組の書き出し（共有シートへ。閉じたら一時ファイルを消す）、JSON の取り込み（ファイルを選ぶ。読めない・フィードが取れない・FREE の上限はそれぞれ理由を出す）、選んだフォルダの一括削除（確認あり、子フォルダも消える）、購入時の状態へ戻す（確認あり）、すべて選択・選択を解除、フォルダの階層と番組の一覧。
- 番組管理（`show_management_page.dart`、`lib/data/show_merge.dart`）: 同じ題の番組をまとめる（1組ずつ・全部）、番組を消す（iCloud 同期がオンなら注意書きを足す）。まとめ方は Swift `ShowDuplicateMergeService` と同じ（回の多い方・古い方を残す、同じ回は状態を寄せて消す、並びを詰め直す、外す番組の設定を付け替える、ローカルのブックマークを消す）。
- iCloud 同期: 入口とオン・オフの保存だけ。同期の本体・今すぐ同期・最終同期はステップ14（画面に「まだ動かない」と出す）。購入時の状態へ戻すの「iCloud のデータも消す」も、切り替えは置いたが消す処理はステップ14。
- ヘルプ（`help_sheet.dart`）: アイコン・版、はじめに、開閉する手順の行（Swift と同じ並び・色）、プライバシー説明への入口（シートの中で進み、戻れる）。
- プラン（`plan_sheet.dart`）: 今のプラン、件数の上限、PREMIUM へのボタンと購入の復元（押すと「準備中」の知らせ。StoreKit はステップ14）、DEBUG ビルドだけのプラン切り替え（開発者モードとは別物）。
- 「…」メニューの設定・プラン・ヘルプを、仮のシートから本物に替えた。
- 操作音（`provideFeedback`）: 設定がオンなら鳴らす。iOS 側は Swift と同じく 1200Hz・20ms の短い音、再生中はシステム音（再生のセッションとぶつからないように）。
- 購入時の状態へ戻す（`lib/data/factory_reset.dart`）: 再生を止めて外す、ライブラリを全部消す、この画面の設定と古いテーマのキーを消す、言語を英語へ、検索の同意を未決定へ、ダウンロード・取り込んだファイル・ブックマーク・共有の一時データ・一時ファイル・開発者モードの記録・画像のキャッシュを消す、既定のフォルダを入れ直す。スタートアップ・使い方の表示とプランは残す（Swift と同じ）。
- iOS 側（`ios/Runner/AppServicesChannel.swift`、`PlaybackRecord.swift`）: 版、ファイルの共有、JSON を選ぶ、ログの書き出し、操作音、ファイルの片付け。
- 再生の記録（開発者モードのときだけ、直近200件、再起動後も残る、キーは Swift と同じ `playbackStartLog`）。行の形は Swift `recordPlaybackTrigger` と同じ（event / trigger / wasPlaying / app / deviceLocked / route / episodeID / position / lastInterruption）。記録するのは、読み込み（`trigger` は select・autoNext・skipNext・restore を Flutter 側から渡す）、再開、一時停止、機器の切断で止まったとき、リピート、シーク・15秒（from / to / delta）、読み込み直し、割り込みの始まりと終わり。ログの書き出しは Swift `DebugLogExporter` と同じ見出し・並び（ヘッダー、きっかけ、直近6時間の詳細ログ）。

### 途中で見つけて直したもの

- Runner の Info.plist が、Xcode の「Info.plist を作る」設定で上書きされ、版（CFBundleShortVersionString）が空、名前が Runner になっていた（ステップ1から）。Runner だけこの設定を切った。版は pubspec の 1.0.0 (1) になる。
- 設定の最初の画面が、上に画面を積んでいる間に作り直されると、戻ったあとも × ではなく「戻る」のままだった。「最初の画面か」で決めるようにした。
- 切り替えの行が、まとまりの見出し・注記と1つの読み上げ項目にまとまっていた（自動再生の行など）。行ごとに分けた。

### 確認したこと

- `flutter analyze` 問題なし。`flutter test` 155件合格（ステップ12で16件）。
  - 言語を選ぶとその場で切り替わり、ライブラリも変わり、保存される。選択でキーボードが出ない。
  - 日付・触覚・操作音・シェイク秒数（端で止まる）・自動再生と選び方が保存される。スタートアップをオフにすると使い方もオフで押せない。
  - 再生済みを隠す設定がすぐライブラリに効く。自動再生をオンにして番組を外すと、番組の最後で外した番組を飛ばして次へ進む。
  - ヘルプ → プライバシー → 戻る。開閉の行。版の表示。
  - 開発者モードの7回、ログ共有の前の説明（取り消すと共有しない）。
  - プランの上限表示、DEBUG の切り替え。Release では切り替えを出さない。
  - 書き出し（何も選ばないと書き出さない）、書き出したものの取り込み、読めないファイル、フォルダの一括削除、購入時の状態へ戻す、番組のまとめと削除、iCloud の入口、iPad では触覚を出さない。
- シミュレータ（iPhone 17 Pro、iPad Air）。XCUITest で実際に押した（`ios/RunnerUITests/SettingsUITests.swift`）。iPhone は入れ直して空から5本とも合格、iPad は画面の4本が合格。
  - 言語を変えると文言が切り替わる: English を押すと設定・ライブラリが英語になり、起動し直しても英語のまま。日本語へ戻した。
  - 選択でキーボードが出ない: 日付・操作音・増減・自動再生の切り替えのあと、どれもキーボードは0。
  - ヘルプからプライバシー説明へ行ける: ヘルプ（版 1.0.0 (1)）→ 下へ送ってプライバシー → 戻るでヘルプへ。
  - 設定がライブラリと再生に効く: RSS で3回分の番組を登録し、日付が 2025/12/02 → 日付の形を変えると 02/12/2025。回B を再生済みにして「再生スキップ」をオン、回A を再生して「次へ」で回C（回B を飛ばした）。「非表示」をオンにすると回B が一覧から消えた。
  - 開発者モード: 最下部を7回で「開発者モードを有効にしました」と「再生ログを共有」が出た。そのあとの再生で、アプリの設定ファイルに記録が残った（`start trigger=select` → `start trigger=skipNext … newEpisodeID=…12c` → `pause trigger=app` → `loadPaused trigger=restore`）。
  - プラン: FREE の上限 3件・5件、PREMIUM に切り替えると無制限、アップグレードのボタンが消える。
  - 画面を目で確かめた: 設定（言語・案内・表示と操作）、再生オプション、ヘルプ、プライバシー、プラン（iPhone・iPad）。

### 未確認のこと

- ログの共有シートで実際にどこかへ渡すこと、書き出した JSON を共有シートから保存すること、ファイル App から JSON を選ぶこと（シミュレータでは押していない。ウィジェットテストまで）。
- 書き出したログの中身（OSLogStore の詳細ログ部分）を目で見ること。
- 操作音が実際に鳴ること、触覚の強さ（シミュレータでは分からない）。
- 購入時の状態へ戻すをシミュレータで（ウィジェットテストまで）。
- 実機、英語・ベトナム語での見た目（言語の切り替えは英語で確かめた）。

### 気をつけること

- FREE で、同じ名前のフォルダがある状態に書き出しを取り込むと、「(2)」付きのフォルダが増えて上限で止まる（ステップ6の既知の点）。理由（「FREE プランではこれ以上フォルダを作成できません…」）は画面に出る。案内の言葉を足すかはステップ14（購入）と一緒に決める。
- UI テストは手元のサーバー（127.0.0.1:8766、`feed12.xml`）と `UI_TEST=true` のビルドを前提にしている。


## ステップ13 — ダウンロード・更新・シェイク・フィード（合格、2026-12-24、シミュレータのみ）

### 作ったもの

- **ダウンロード**（`lib/data/episode_downloads.dart`、Swift `EpisodeDownloadService`）
  - 置き場所は `Application Support/EpisodeDownloads`。落とし終えてから名前を付け替える（途中で失敗したら半端なファイルを残さない）。消したエピソードの分は保存しない。
  - ボタンはエピソードの行（☆の横。済みは緑の ✓、落としている間はくるくる）と再生画面（%も出す）。失敗は知らせる。ネットの音声でなければ出さない。
  - 再生はダウンロード済みのファイルを先に使う（`NowPlaying.playableURL`）。
  - 保存したパスが古いアプリの入れ物のものでも、今の `Application Support` に付け直して探す（`resolveStoredFilePath`。取り込んだローカルファイルのコピーにも効く）。
- **更新**（`lib/data/library_refresh.dart`、`lib/state/auto_refresh.dart`、Swift `FeedRefreshService`）
  - 起動直後は間隔 0、前面に戻ったら 30 秒、前面にいる間は 900 秒ごとに最小間隔 600 秒。裏へ回ったら繰り返しを止める。
  - 手動（「…」・引っ張る）と自動は同じ関数。同時に2回は走らない。
- **新着印**: 更新で入った回は、その番組の既存の最新日付より後か、日付が無ければ新着（Swift `shouldMarkAsNew`）。番組とフォルダの 🟢 は今までの仕組みで付く。
- **シェイクで巻き戻し**（`ios/Runner/OsmFlutterViewController.swift`、`PlayerEngine.shakeRewind`）
  - 設定の秒数（5〜180）だけ戻る。一時停止中でも戻す。再生の正は1系統のまま（エンジンの `skip`、きっかけは `shake`）。
  - 文字を入力している間（first responder がキーボード入力を受けるとき）は戻さない。
  - 見えない部品を first responder にしない（Swift の `ShakeDetectView` の作りは移さない）。
- ステップ10・11で済んでいたもの: 通信待ちからの復帰（終わり以外は位置を保つ）、配信元が遅いときは読み込み直さずに待つ、File Provider 上のファイルの準備表示。

### Swift 版との違い

- **手動の更新でも新着を付ける。** Swift は手動の更新では付けず、自動の更新だけ付けていた。同じ関数にまとめたので、どちらでも付く。
- **ダウンロードのファイル名の末尾に元の拡張子を付ける。** Swift と同じ置き換えだと、URL に `?` が付くと名前が `….m4a_f=13a` になる。シミュレータでは、その名前のファイルを iOS が音声と分からず再生できなかった。名前の付け方以外は Swift と同じ。
- **シェイクの受け口。** Swift は見えない部品を first responder にしていた。Flutter 版は画面の入れ物（Flutter の画面を継いだもの）で受ける。シェイクの知らせは Flutter の画面で止まり、AppDelegate までは届かないことを記録で確かめた。

### 確かめたこと

- `flutter analyze` 問題なし。`flutter test` 163件合格（ステップ13で8件、`test/downloads_refresh_test.dart`）。
  - 行のボタンでダウンロード → ファイルがあり、再生はファイルから → 消すとファイルも消え、ネットの URL へ戻る。
  - 失敗（404）は知らせ、何も残さない。再生画面のボタン。
  - 古い入れ物のパスの付け直し、ファイル名、新着の決め方（新しい日付・古い日付・日付なし）、自動の更新の間隔（0・30秒・600秒）。
- シミュレータ（iPhone 17 Pro）。XCUITest で実際に押した（`ios/RunnerUITests/DownloadShakeUITests.swift`）。シミュレータの外の操作（シェイク、フィードの更新、サーバーを止める）は手元のスクリプトに合図して行った。入れ直して空から合格。
  - **ダウンロードした回を、機内モード相当でも再生できる:** 回A をダウンロード（緑の ✓）→ 手元のサーバーを止める → 回A を再生すると、再生画面の時刻が 8秒 → 12秒 と進んだ。
  - **シェイクで設定秒数だけ戻る:** 回B を約20秒再生してシェイク。再生の記録は `seek trigger=shake … from=20.7 to=5.0`（表示中の20秒から15秒戻した。設定は既定の15秒）。
  - **入力中は戻さない:** 検索欄に入力している間にシェイクしても、記録に移動は増えなかった。
  - **更新で新着エピソードが増える:** フィードに回D を足し、ホームへ出て32秒後に戻ると、自動の更新で回D が増え、回D・番組・フォルダに 🟢 が付いた。
  - **キーボードが出ない:** シェイクのあと、再生画面のスライダーを動かしたあと、どちらもキーボードは0。

### 途中で見つけて直したもの

- シェイクを AppDelegate で受けていたが、届いていなかった（上の「受け口」）。
- ダウンロードしたファイルが再生できなかった（上の「ファイル名」）。

### 未確認のこと

- 実機のシェイク（シミュレータでは UIKit のシェイクの知らせを送って確かめた）。
- 本物の機内モード（手元のサーバーを止めて代わりにした）。
- 900 秒ごとの繰り返しの実際の時間経過（間隔の判定はテストで確かめた）。
- 大きなファイルのダウンロード、途中で通信が切れたとき、ダウンロード中にアプリが裏へ回ったとき（Swift と同じく裏では続けない作り）。
- iPad での見た目。

### 気をつけること

- UI テストは手元のサーバー（127.0.0.1:8766、`feed13.xml`）と `scratchpad/s13/orchestrate.sh`、`UI_TEST=true` のビルドを前提にしている。

## ステップ14 — iCloud、購入、共有拡張の仕上げ（合格、2026-12-24、シミュレータのみ）

### 作ったもの

- **iCloud 同期**（`lib/data/cloud_sync.dart`、`ios/Runner/CloudKeyValueChannel.swift`、Swift `ICloudSyncManager`）
  - キーは Swift と同じ `osmPod-sync-v1` / `osmPod-sync-v1-ts`。中身は Swift と同じ書き出し JSON（`OsmPodLibraryExport`）を、キーを並べて字下げなしで書く。時刻は 2001 年起点の秒。1,000,000 バイト以上なら送らず、理由を出す。
  - 既定はオフ。起動時と前面に戻ったときに受け（相手の方が新しいときだけ）、裏へ回ったら送る。他の端末からの変更の知らせでも受ける。
  - 「今すぐ同期」: 相手が新しければ受け、そうでなければ送る。iCloud にサインインしていなければ、その旨を出して同期しない。
  - 送るのは全部のフォルダと番組（名前・URL・再生の状態）。設定・ダウンロードした音声・画像は入れない。
  - 受けた分は足して合わせる（`LibraryTransfer.syncImport`）。同じ階層に同じ名前のフォルダがあればそれを使うので、同期のたびに「(2)」が増えない。設定は当てない。取り込み（ステップ6）と同期は、書き込みの部分を共有の `_LibraryWriter` にまとめた。
  - 購入時の状態へ戻すで「iCloud のデータも削除」を選ぶと、同期データを消して同期をオフにする。
  - 権限（entitlement）はキー値の識別子 `$(TeamIdentifierPrefix)$(CFBundleIdentifier)`。開発用の実際の値は `ELS6C2V4CR.com.osamushikubo.osmPod.flutter` で、Swift 版本番（`….com.osamushikubo.osmPod`）の値とは混ざらない。本番につなぐのは置き換えて出すと決めてから。
- **購入と復元**（`lib/state/purchases.dart`、`ios/Runner/StoreChannel.swift`、Swift `PlanStore`）
  - 商品 ID は Swift と同じ `com.osamushikubo.osmPod.upgrade`（買い切り）。StoreKit 2。
  - 起動時・前面に戻ったときに App Store の権利とプランを合わせる。権利が無ければ FREE に戻す（返金のあとも PREMIUM のまま残らない）。起動時から取引の知らせを受け続け、取引の完了処理は1度だけ。
  - 失敗の知らせは Swift と同じ分け方（通信・地域・商品が無い・検証の失敗・その他）。取り消しと承認待ちは何も出さない。
  - 開発中の確かめ用に、StoreKit の試験用の設定 `ios/Runner/osmPodDev.storekit` を作り、scheme の実行と UI テストで使う（App Store には届かない）。値段の 480 は試験用の仮の値。
- **共有拡張**: Bundle ID（`com.osamushikubo.osmPod.flutter.share`）、URL scheme（`osmpod-flutter`）、ペーストボード名（`com.osamushikubo.osmPod.flutter.shareImport`）はステップ11で本番と分けてある。今回、**開発用の表示名を「osmPod Dev」にした**（本体と共有拡張。ビルド設定 `OSM_DISPLAY_NAME`）。共有先の列には本体の名前が出るため、Swift 版と同じ「osmPod」が2つ並び、ステップ11の確認中に取り違えていた。出すときの名前は置き換えの判断と一緒に決める。

### Swift 版との違い

- 最終同期は「◯分前」ではなく日時で出す。
- 開発用の表示名「osmPod Dev」（上）。

### 確かめたこと

- `flutter analyze` 問題なし。`flutter test` 174件合格（ステップ14で12件、`test/cloud_purchase_test.dart`）。
  - 同期は既定でオフで、オフの間は送らず受けない。画面でオンにして「今すぐ同期」で送り、最終同期が出る。サインインしていなければその旨。
  - 同期データ: 一番上のキーは Swift の6つだけで、`settings` が無い。ダウンロードしたファイルのパス・画像の URL が入らない。字下げなし。1 MB 未満。時刻は 2001 年起点。
  - 2台目が受けると、フォルダ・番組・再生済み・お気に入り・位置が同じになる。もう一度受けても、フォルダも番組も増えない。
  - 前面に戻ったとき、手元の方が新しければ受けない。他の端末の変更の知らせで受ける。
  - データを消すと同期もオフ。購入時の状態へ戻すで選ぶと消える。
  - 購入前は FREE、買うと PREMIUM と知らせ。取り消しは何も出さない、通信の失敗はその知らせ。復元（無い・ある）。起動時の突き合わせで、権利が無ければ FREE、他の端末の購入の知らせで PREMIUM。
- シミュレータ（iPhone 17 Pro）。XCUITest で実際に押した（`ios/RunnerUITests/PurchaseSyncUITests.swift`）。入れ直して空から4本とも合格。
  - **同期オフが既定**: iCloud 同期の切り替えはオフ、「今すぐ同期」は出ない。オンにすると「iCloud が利用できません…」（シミュレータは iCloud にサインインしていない）。
  - **購入前は FREE、復元できる**: FREE → 復元で「復元できる購入が見つかりませんでした。」→ アップグレードで「PREMIUM へのアップグレードが完了しました。」→ DEBUG の切り替えで FREE にして復元すると「購入を復元しました。」で PREMIUM。
  - 保存したプランを FREE にして起動し直すと、権利を見て PREMIUM に戻る。試験環境で返金すると、次の起動で FREE に戻る。
  - **開発用の共有拡張が開発用の本体だけを開く**: `osmpod-flutter://` で開発用の本体が開き、Swift 版（シミュレータに入っている本番）は開かない。Safari の共有の列は「osmPod」（Swift 版）と「osmPod Dev」が分かれて並び、「osmPod Dev」を選ぶと開発用の本体に取り込み画面が出た。Swift 版は前に出なかった。
  - **同期データにダウンロード音声と画像が入っていない**: 上のテストで確かめた（シミュレータでは iCloud に送れないため）。

### 未確認のこと

- iCloud の実際の同期（送る・受ける・他の端末からの知らせ）。シミュレータは iCloud にサインインしておらず、サインインはしない。2台の実機で確かめる必要がある。
- 実機で作るとき、開発用の Bundle ID に iCloud（キー値）の機能を付ける必要がある（Xcode の自動署名で付く見込み。Apple Developer のアカウント側の変更になる）。
- 本物の App Store（Sandbox）での購入。商品は本番の Bundle ID に結び付いているので、開発用の Bundle ID のままでは Sandbox でも買えない。試験用の設定でだけ確かめた。
- 承認待ち（ファミリー共有の承認など）の購入、別の端末で買ったときの知らせ（テストまで）。
- iPad での見た目。

### 気をつけること

- 購入の UI テストは StoreKit の試験用の設定（`RunnerUITests/osmPodDev.storekit`）を使う。DEBUG のプラン切り替えで PREMIUM にしても、起動時・前面に戻ったときの突き合わせで FREE に戻る（Swift と同じ動き）。
- ステップ12の「FREE でファイルを取り込むと『(2)』付きのフォルダで上限に当たる」は、ファイルの取り込みでは変わっていない（同期では同じ名前を使うので起きない）。案内の言葉は足していない。


## ステップ15 — 見た目の突き合わせ（2026-12-24）

見た目は利用者の指示で osmStroll 風に作り直している（上の「見た目」）。この突き合わせでは、色や面の作りは新しい見た目のまま、画面の構成（並び・部品・ヘッダー・ミニプレーヤー・再生画面・iPad の左右分割）を Swift 版に合わせた。

### 見比べ方

- 両方のシミュレータに Swift 版の今のソース（1.86）を作って入れ、Flutter 版と同じ番組（手元のフィード `tour.xml`、3回分）を入れた。Swift 版のソースは書き換えていない（ビルドだけ）。
- XCUITest `ios/RunnerUITests/TourUITests.swift` で、両方を同じ道順で押して撮った。iPhone 17 Pro（縦）と iPad Air 11（横）。
- 見比べた画面: スタートアップ、使い方、ライブラリ（番組を開いた状態）、検索、ミニプレーヤー、再生画面、「…」メニュー、番組追加、設定（表示と操作・再生とデータを開いた状態）、再生オプション、ヘルプ、プラン、iPad 横の2ペイン（再生なし・再生中・設定・プラン）。

### Swift 版に寄せて直したもの

- 再生画面のボタンの並びを Swift と同じ「リピート・お気に入り・ダウンロード」にした（ダウンロードが真ん中だった）。
- 設定の言語を、Swift の Form の Picker と同じ「題と今の値の1行、押すと選択肢」にした（3つの ✓ 行だった）。触覚の強さ・自動再生の順番も同じ形（`MenuPickerRow`）。日付の形は Swift の `.segmented` と同じく題を出さない横並び。
- シェイクで戻す秒数を、Swift と同じく再生オプションの1行（今の秒数と ›）から開く別の画面（`ShakeRewindPage`）で変えるようにした（再生オプションの中の増減ボタンだった）。
- プラン管理の × を Swift と同じ右上にした（`SheetPage(closeOnTrailing: true)`）。
- iPad のシート（設定・ヘルプ・プラン・番組追加など）を、Swift の `.sheet` と同じく中央に浮いた小さめのシート（幅 580 まで・高さ 760 まで、外側を押すと閉じる）にした。画面いっぱいに広がっていた（`lib/widgets/sheet.dart` の `_FormSheetRoute`）。

### 同じ構成だったもの

- スタートアップ・使い方（アイコン、題、説明、「次回から表示しない」、下の大きなボタン、右上の言語）。
- ライブラリ（上のボタン4つ → 検索欄 → フォルダのカード、カードの中に番組、番組の中に回の行、回の行の ☆ と ダウンロード）。
- ミニプレーヤー（画像・題・番組名・15秒戻る・再生・15秒進む）、検索結果の出し方、「…」メニュー（4つと3つの升）、ヘルプの項目の並び、プランの並び。
- iPad 横の左右分割（左がライブラリ、右が再生画面。再生していないときの案内の出し方も同じ）。

### 残っている違い（利用者の指示によるもの。未解決の差分ではない）

- 色・面・影・丸いバッジなどの見た目（osmStroll 風。利用者の指示）。ライブラリの上の「osmPod」の題もこの見た目の一部。
- フォルダの ＋、番組追加の先頭の「登録先フォルダ」と方法の 2×2 の升、追加しても閉じない動き（「フォルダ作成→番組登録をポンポンと」の指示）。
- 設定の左上の ×（Swift 版は下へ引いて閉じるだけで、閉じるボタンが無い）。閉じ方を増やしただけで、設定の項目は同じ。
- 再生画面の「概要」は指示書の第9節（ステップ10の項目）にあるので残す（Swift 版の再生画面には無い）。

### 文字の折り返しの総点検（利用者の指示。osmStroll と同じやり方）

`integration_test/text_fit_test.dart` が全画面を開いて下まで送り、はみ出し（CUT）・右の部品に押された折り返し（SQUEEZE）・最後の行が1〜2文字（ORPHAN）を拾う。画面: プライバシー、スタートアップ、使い方、ライブラリ（長い題の番組・回・子フォルダ・途中まで聴いた回・ミニプレーヤー）、番組を開いた状態、検索・検索なし、再生画面、「…」メニュー、並び替え、フォルダの長押しメニュー、番組追加の4つの方法、試聴、共有からの取り込み、フォルダ作成、エピソード選び、フォルダに追加、設定（開閉の行をすべて開く）、再生オプション（自動再生オン・オフ）、シェイク、自動再生から外す番組、データ管理の3画面、番組管理、ヘルプ（全部開く）、プラン。
iPhone（幅402・375）と iPad（横 1180×820・縦 820×1180）× 文字の大きさ 標準と最大（本文 23pt、1.353 倍）× 日本語・英語・ベトナム語の24通り。osmStroll の `fitted_text.dart`（`BalancedText`・`ShrinkingText`）と `trailing_row.dart` を持ってきて使った。

見つかって直したもの:
- 番組追加の方法の升「Google AIで探／す」（1文字だけ次の行）。→ 語の切れ目でだけ折り返し、行の長さをそろえる（`BalancedText`）。
- 設定の行が右の部品に押されて折り返す（「Factory Reset時にiCloud同期データも削除」「別のエピソードを自動再生する」、ベトナム語の多くの行）。→ 題と右の部品が1行に並ばないときは、右の部品を次の行の右端へ回す（`OsmSettingsRow` に `TrailingRow`）。
- 自動再生の順番の値「新しいエピソードから」が切れる。→ 上と同じ。
- 「…」メニューの札が文字を大きくすると欠ける・「番組情報を更／新」。→ 文字に合わせて高さを伸ばす（3行まで）、語の切れ目で折り返す。
- 検索欄の案内が英語・ベトナム語・大きな文字で切れる（ライブラリ、番組検索、エピソード選び）。→ 入らなければ「検索」。Google AI の欄は「例：」を外し、それでも入らなければ2行まで折り返す。
- シートの題がベトナム語で切れる。→ iOS と同じく文字の大きさの設定では大きくせず、少し縮めてから「…」。
- ヘルプの手順、長押しメニュー、並び替えの説明、使い方の題、短い注記（40字まで）、試聴の「取得できませんでした」、同意の状態の文で最後の行が1〜2文字。→ `BalancedText`（短い注記は `noteText`）。

点検の数え方: 2列の升の隣の升は「押している部品」に数えない（いちばん近い横並びだけを見る）。「›」のような小さな印（幅40未満）も数えない（次の行へ回せないため。`TrailingRow` と同じ決まり）。`BalancedText` の最後の行が2文字の語（「更新」）なのはよい（語の切れ目なので）。1文字は拾う。

結果: 24通りとも、はみ出し・押された折り返し・1文字だけの行は0件。残るのは、わざと長くした番組名・回の題・子フォルダ名・URL が「…」で切れるもの（251件）で、どれも Swift 版と同じ行数の決まり（再生画面の題は2行、番組名・回の題・一覧は1行）。

### 確かめたこと

- `flutter analyze` 問題なし。`flutter test` 174件合格（設定のテストを新しい言語の行・シェイクの画面に合わせた）。
- 結合テスト `integration_test/text_fit_test.dart`（上の24通り）合格。
- 画面のテスト（XCUITest、iPhone、入れ直して空から）: `AddShowUITests` 7本、`SettingsUITests` 5本、`PurchaseSyncUITests` 4本が合格。`AddShowUITests.test4_shareFromSafari` は、ステップ14で開発版の共有先の名前を「osmPod Dev」に変えたあとも「osmPod」（Swift 版の拡張）を押していたので落ちた。「osmPod Dev」を押すように直して合格。
- iPad 横で、設定・再生オプション・番組追加・プランが中央に浮いたシートで開くことを撮って確かめた。

### 未確認のこと

- `DownloadShakeUITests` は今回流していない（手元のフィードを途中で書き換える仕掛けが要る）。変えたのは再生画面のボタンの並びだけで、テストはボタンを名前で押す。
- 「さらに大きな文字」（アクセシビリティの大きさ）での点検。
- 実機での見た目。iPad の縦は点検（大きさを変えた画面）だけで、Swift 版との見比べは横だけ。

### 気をつけること

- 見比べの途中、古い `AddShowUITests.test4` が Swift 版の共有拡張を押したので、シミュレータの Swift 版に確認用の URL（`feed3.xml`）がまた残っている。シミュレータだけで、実機や本番のデータには触れていない。
- シミュレータの Swift 版は 1.79 から今のソースの 1.86（Debug）に入れ替えた（データはそのまま）。
- 点検は `flutter test integration_test/text_fit_test.dart -d <シミュレータ> --dart-define=FIT_SIZES=402x874,375x667`（iPad は `1180x820,820x1180`）。`FIT_OUT` に絵を残す。

## 2026-12-24 シェイクの巻き戻し：オフにできるように・再生直後は戻さない（利用者の指示）

Swift 版 1.86 の再生記録で、再生ボタンを押した 3.5 秒後に `trigger=shake` で 15.9 秒戻っていた（再生してすぐしまう動きに反応）。Swift 版は公開中の版で打ち止めなので、Flutter 版だけ直す。

- 設定に「端末を振って巻き戻す」のオン・オフを足した（`shakeRewindEnabled`、既定オン。Swift 版に無い設定）。オフのあいだは秒数の行を出さず、再生オプションの行は「オフ」。秒数は消さずに残す。購入時の状態へ戻すと既定（オン）に戻る。ライブラリの書き出し形式は Swift 版と同じのまま（この設定は入れない）。
- ネイティブ（`PlayerEngine.shakeRewind`）は同じキーを `UserDefaults` から読む。利用者の操作で再生を始めた・再開してから 5 秒は戻さず、記録に `shakeIgnored`（経過秒数つき）を残す。割り込み後の自動再開や読み込み直しは「始めた」に数えない。
- 文言3つ（オン・オフの題、「オフ」、5秒の注記）は Flutter 版で足した文言として `app_strings.dart` に手で書いた。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 175件合格（オン・オフの画面のテストと既定値を追加）、`flutter build ios --simulator --debug` 成功。

未確認: 実機で振ったときの動き（再生直後の5秒・オフ）。`DownloadShakeUITests` は流していない。文字の折り返しの点検（`text_fit_test`）は、シェイクの画面に行が増えたが流していない。

## 2026-12-24 開発用のプラン切り替え（osmStroll と同じ。利用者の指示）

- プランの画面の「開発者メニュー（テスト用プラン FREE / PREMIUM）」を、Debug ビルドだけでなく、開発用の署名で入れたアプリ（Xcode から入れた Release 版・Ad Hoc・シミュレータ）にも出す。見分け方は osmStroll と同じく `embedded.mobileprovision` の有無（`AppServicesChannel` の `isDeveloperBuild`。App Store と TestFlight の版では外れる）。起動時に1回聞いて `PlanStore.isDeveloperBuild` に持つ。
- 開発用の署名のアプリでは、起動時・前面に戻ったときの App Store との突き合わせ（`Purchases.syncPlanWithStore`）と「購入を復元」で、権利が無くても FREE に戻さない。戻すと、切り替えた PREMIUM が次に開いたとき FREE に戻ってしまうため（osmStroll も戻さない）。App Store の版の動き（権利が無ければ FREE）は変えていない。
- 設定の開発者モード（最下部を7回・ログ共有）とは別物のまま。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 176件合格（開発用の署名では FREE に戻さないテストを追加）、`flutter build ios --simulator --debug` と `flutter build ios --release --no-codesign` 成功。

未確認: 実機（Xcode から入れた Release 版）で切り替えが出て、閉じて開き直しても PREMIUM のままか。TestFlight の版で出ないこと。

### 2026-12-24 実機で確認（利用者）

シェイクの巻き戻し（再生直後の5秒・オフ）と、開発用のプラン切り替え（Xcode から入れた版で出て、開き直しても PREMIUM のまま）が、実機で期待どおりに動いた。上の2項目の「未確認: 実機」は解消。

## 2026-12-24 起動時の同意画面をやめる・長いフォルダにも先頭へ／末尾へ（利用者の指示。Flutter 版だけ）

- 検索の同意（iTunes Search API への送信）を、起動時の全画面では聞かない。番組追加の「検索」を開いたとき、同意がまだなら、送る中身の説明（`consentFooter`）と「同意する」「プライバシーを開く」をその場に出す（`search_tab.dart` `_ConsentNeeded`）。同意するまで何も送らないのは前と同じ。共有から届いた URL の取り込みも、同意を待たずに出す。`PrivacyScreen` の `requiresDecision`（起動時の全画面用）は使い道が無くなったので消した。設定・ヘルプのプライバシーから、同意と取り消しは今までどおりできる。
- 長い一覧の「先頭へ・末尾へ」を、エピソードの一覧（Swift と同じ）に加えて、子フォルダ・番組・ショートカットが10件以上並んだ開いたフォルダにも出す。載せる・外す処理は `JumpListRegistration`（`state/episode_jump.dart`）にまとめ、エピソードの一覧も同じものを使う。対象は今までどおり最後に開いた一覧で、閉じれば一つ前に戻る。
- テスト: 起動の順（同意を聞かずにスタートアップへ）、検索の中で同意すると検索できる、子フォルダ12件で先頭へ・末尾へが動き、畳むと消える。文字の折り返しの点検は、起動時のプライバシーの代わりに「検索の中の同意」（`add-show-consent`）を見る。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 176件合格。

### 2026-12-24 実機で確認（利用者）

起動時に同意画面が出ないこと、検索の中で同意できること、長いフォルダの先頭へ・末尾へが、iPhone と iPad の実機で期待どおりに動いた。
（入れるときに `flutter install` を使ったため、両端末の osmPod Dev のデータは消えた。今後は `flutter run` か Xcode から入れる。）

## 2026-12-24 バージョンを 2.0.0 に（利用者の決定）

- Flutter 版のバージョンは 2.0.0（`pubspec.yaml` の `version: 2.0.0+1`。ビルド番号は 1 から）。Swift 版の最後の公開は 1.86。アプリと共有拡張の番号は、どちらもこの1か所から入る（共有拡張はビルド時にアプリの番号を写す）。
- Bundle ID はまだ開発用の `com.osamushikubo.osmPod.flutter` のまま。本番への切り替え（置き換え出荷）は別に決める。

## 2026-12-24 申請の準備（v2.0.0 を osmPod の更新として出す。利用者の指示）

- **Swift 版からの引き継ぎ**（新規。指示書7で範囲外としていた「端末内ストア引き継ぎ」を、置き換えて出すと決まったので作った）。
  - ネイティブ `ios/Runner/SwiftLibraryMigration.swift`: Swift 版の SwiftData（`Application Support/default.store`）を、Swift 版と同じモデル定義の写しで読み取り専用（`allowsSave: false`）で開き、番組・エピソード（再生位置・再生済み・お気に入り・新着・ダウンロードしたファイルの場所）・フォルダ（親子・お気に入りルート）・フォルダの中身・ショートカットを JSON にする（チャンネル `readSwiftLibrary`）。
  - Dart `lib/data/swift_migration.dart`: 起動時、データベースを開いた直後・既定フォルダを作る前に一度だけ、1つの書き込みで写す。フィードは読み直さない（通信が無くても全部移る）。印 `flutterMigration.swiftLibrary`。番組がすでにあれば写さない。読めなければ印を立てずに次の起動で試す（そのとき作った既定フォルダは置き換える）。
  - 設定はキーが同じなのでそのまま読める。型の違う4つ（日時2つ、フォルダの開閉の辞書2つ）だけ、Dart が読む前に AppDelegate で直す（開閉の記憶のキーは、作成時刻をミリ秒に丸めた Flutter 版の書き方に直す）。
  - Swift 版のストアは残し、購入時の状態へ戻すときに消す。
  - 確かめたこと: テスト4件（全部写る・ストアが無い・読めない→次の起動・すでに番組がある）。シミュレータで、Swift 版 1.86 の入った端末に本番の Bundle ID の Flutter 版を上書きして起動し、番組1・回3（再生済み2）・フォルダ3・フォルダの中身・開いた番組の記憶・言語・検索の同意が引き継がれた。
- **本番の版の作り方**: ビルド構成 `Release-prod` とスキーム `prod`（Flutter の flavor）を足した。`flutter build ipa --flavor prod` で、Bundle ID `com.osamushikubo.osmPod`（共有拡張 `com.osamushikubo.osmPod.ShareImport`）、表示名 osmPod、URL scheme `osmpod`、ペーストボード `com.osamushikubo.osmPod.shareImport` になる（どれも Swift 版と同じ）。iCloud キー値も Swift 版と同じ識別子になる。普段の実行・テストは今までどおり開発用（osmPod Dev）。`prod` スキームは試験用の StoreKit の設定を使わない。
- **Info.plist に画面の向きと全画面を入れた**。ビルド設定の `INFOPLIST_KEY_*` は、自前の Info.plist を使う Runner では効いておらず、向きの制限も `UIRequiresFullScreen` も入っていなかった。Swift 版と同じく iPhone は縦だけ、iPad は4方向、全画面。
- **プライバシーマニフェスト**（`ios/Runner/PrivacyInfo.xcprivacy`）: UserDefaults（CA92.1）と起動からの経過時間（35F9.1、シェイクと再生の経過の計測）。収集・トラッキングなし。
- 申請書: `docs/app-store-metadata-ja.md`（2.0.0 の最新情報・概要の1行・審査員へのメモ・チェックリスト）、`docs/app-review-notes-ja-send.txt`、`docs/privacy-policy-ja.md`（購入時の状態へ戻すの段落、最終更新日）。
- 文字の折り返しの点検を流し直した: 24通り合格。はみ出し・押された折り返し・1文字だけの行は0件。「…」で切れるのは、わざと長くした名前の256件（検索の中の同意の画面で、登録先のフォルダ名の5件が増えただけ）。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 180件合格、`flutter build ipa --flavor prod` 成功（中の Info.plist・共有拡張・権限の値を確かめた。`get-task-allow` は false）。

未確認: 実機で 1.86 から上書きしたときの引き継ぎ（TestFlight で確かめるのがよい）。本物の App Store での購入・復元。iCloud 同期（2台）。スクリーンショット（新しい見た目で撮り直しが要る）。起動画面は Flutter の既定（白地）のまま（Swift 版も白地）。
- シミュレータ（iPhone 17 Pro）の Swift 版は、この確かめで Flutter 版に置き換わった。元のデータは控えてある（作業用フォルダ）。

## 2026-12-25 TestFlight での確認
- 申請用のビルド 2.0.0 (1) を Xcode の Organizer からアップロードし、TestFlight の内部テストで、公開版 1.86 の入った実機に上書きで入れた。
- ライブラリ、再生位置、設定が引き継がれていることを確かめた。
- 購入: TestFlight はサンドボックスにつながるため、1.86 の本番の購入は見つからず FREE になり、復元も「見つかりません」になる（想定どおり）。テスト購入で PREMIUM になることを確かめた。PREMIUM のときは Swift 版と同じく復元ボタンを隠す。2台目での復元の確認は見送った。
- 再生済みの印とダウンロード済みの回が引き継がれていることを確かめた。
- 2台での iCloud 同期の確認は見送った。
- Safari からの共有で番組を追加できることを確かめた。
- TestFlight 版で開発者メニュー（プランの切り替え）が出ないことを確かめた。

## 2026-12-25 申請用のスクリーンショット・左右の安全域・ぶつかりの点検（利用者の指示）

- **左右の安全域を全画面でまとめて避ける**（`main.dart` の `builder`）。iPhone Duo は右上の時計の列が右に 84pt の安全域になり、ライブラリのボタンやカードがその下にもぐっていた。左右の余白をアプリ全体の外側で取り、中の画面には左右の安全域を渡さない（上下はそれぞれの画面が今までどおり見る）。テスト: `library_screen_test.dart`「右の安全域（iPhone Duo の時計の列）にボタンやカードがもぐらない」（直す前の `main.dart` では落ちることを確かめた）。
- **ライブラリ上部の題「osmPod」を外した**。狭い幅や大きい文字で右のボタンとぶつかるため。`SceneNavBar` の `title` を消し、ボタンは右寄せ。
- **文字の点検にぶつかりを足した**（`integration_test/text_fit_test.dart`）。いちばん手前に見えている字が、ボタンや別の字に重なる・横に 4pt 未満でくっつく（`COLLIDE`）、字が縮められている（`SHRUNK`）を拾う。スクロールの中で動いている途中のものが、浮いている題やミニプレーヤーの下にもぐるのは数えない。
  - 最後に全部を流したとき（iPhone・iPad）、iPad は0件、iPhone は「番組を追加」の題の下に横の列がもぐる5件が出た。もぐりを縦のスクロールだけで判断するように直したが、そのあと全部は流し直していない。
- **App Store 用のスクリーンショット**: `tool/store_screenshots.sh <UDID> <出力先>` が `integration_test/store_screenshots_test.dart` を流し、場面ごとの合図（`SHOT|名前`）で `simctl io` で撮る。時計 9:41・電池満タン。iPad はステータスバーにアプリ名が出るので、撮るあいだだけ表示名を osmPod にする（終わると `project.pbxproj` を元に戻す）。画面が2つある iPhone Duo は `SHOT_DISPLAYS=1` で左の画面を撮る。
  - 撮ったもの（デスクトップの `osmPod-2.0.0-screenshots`）: ライブラリ・再生画面・番組の検索・フォルダ・ライブラリ内の検索の5枚ずつ。iPhone 6.9 インチ 1320×2868、iPhone Duo 1398×2034、iPad 13 インチ 2064×2752。
  - 撮っている途中で止まった回に、`project.pbxproj` の本番の表示名が「osmPod Dev」のまま残った。コミット済みの osmPod に戻した。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 181件合格、スクリーンショットのテスト3機種とも合格。

未確認: 点検の直しのあとの全部の流し直し。`flutter test` が時々落ちるかどうか（前の作業で5回繰り返して調べかけて、止めた）。iPad の絵の右下に写る小さな弧（iPadOS のウインドウの大きさを変えるつまみと思われる）。

## 2026-12-25 ヘッダの題を外す・左右の安全域・ストア用の絵
- ライブラリ上部の「osmPod」の題を外した（実機で右のボタンとくっついていた）。ボタンは右に寄せる。
- 文字の点検（`text_fit_test`）に2つ足した。SHRUNK：字が縮められている。COLLIDE：字がボタンや別の字に重なる・横に4pt未満でくっつく。見えているかは、中心を押していちばん手前に届くかで決め、スクロールの途中で浮いた部品（題・閉じるボタン・ミニプレーヤー）の下へもぐるものは数えない。直す前のコードで、題とボタンのくっつき（すき間0.4pt）を拾うことを確かめた。
- 全24通り：COLLIDE 5件（どれも「番組を追加」の題の下へ、横に送るフォルダの丸ボタンがもぐったもの）、CUT 256件は前回と同じ意図した「…」。COLLIDE 5件は誤検出で、縦のスクロールを見るように直した（直した判定での24通りの流し直しはまだ）。
- iPhone Duo は時計の列が右上にあり、安全域が右に 84pt（上は 0）。多くの画面が右の安全域を見ておらず、ボタンや一覧が時計の下にもぐっていた。`CupertinoApp.builder` で左右の安全域を全画面まとめて避けるようにした（テスト：`library_screen_test` の「右の安全域」）。
- ストア用の絵：`tool/store_screenshots.sh <UDID> <出力>` が `integration_test/store_screenshots_test.dart`（架空の番組7つ）の場面ごとに `simctl io` で撮る。時計は 9:41。撮るあいだだけ開発用の表示名を「osmPod」にする（iPad はステータスバーに名前が出る）。iPhone Duo は画面が2つあり `SHOT_DISPLAYS=1` で内側を撮る。iPhone 18 Pro Max（1320×2868）、iPhone Duo（1398×2034）、iPad Pro 13インチ（2064×2752）で各5枚。
- `flutter analyze` 指摘なし、`flutter test` 181件合格。`add_show_screen_test` の「検索して ＋ で追加」が全体実行の4回に1回落ちた（単体では通る。実時間の待ちに頼る作りで、時間の揺れとみている）。
- この変更は TestFlight の 2.0.0 (1) に入っていない。出すならビルド番号を上げて作り直す。

## 2026-12-26 ステータスバーの字が地に溶ける件（利用者の指摘）と、点検の流し直し

利用者の指摘: 設定の iCloud 同期を開いたとき、時刻と電池が白い字で明るい地に乗り、読めない。

- **点検に「ステータスバー」を足した**（`text_fit_test.dart` `_statusBar`）。画面ごとに、時計と電池の場所に実際に描かれている地の明るさと、アプリが選んだ字の色（白か黒。`SystemChrome.latestStyle`）を比べ、明るさの比（WCAG）が 3 未満なら `STATUSBAR` として拾う。上に帯の無い iPhone Duo は右の列を見る。
- 直す前に iPhone で流すと、シート（設定とその中の全ページ、再生画面、番組の追加、フォルダ、ヘルプ、プランなど）が全部引っかかった（比 1.3）。
  - 原因: シート（CupertinoSheetRoute）は、上に見える隙間を「黒い地に白い字」と決めている。前回の左右の安全域の直しで、アプリのいちばん下の地をアプリの地の色（明るい灰色）にしたため、隙間が明るくなっていた。
  - 直し: `AppSafeAreaFrame`（`widgets/status_bar.dart`）にまとめ、いちばん下の地を黒にした（iOS の標準のシートと同じ見た目）。左右の列（iPhone Duo は右の列に時計と電池が出る）の地は、そのときの字の色に合わせる（白い字なら黒、黒い字ならアプリの地の色）。字の色は、毎フレーム描いたあとに、上端で効いている指定を層から引いて決める（RenderView が選ぶのと同じ場所）。
- **iPad 横の2ペイン**: 字の色は横一列で1つ（左のライブラリに合わせて白）なので、右の再生ペインの上で電池が明るい地に溶けていた（Swift 版も同じ組み方）。右ペインのステータスバーの下を、帯の右下と同じ濃い青（`AppPalette.heroEnd`）にし、再生ペインはその下から始める。
- テスト: iPad 横で右ペインの上が濃い青になる（直す前は落ちることを確かめた）。Duo の右の列の地が黒。

点検の流し直し（iPhone 402×874・375×667、iPad 1180×820・820×1180、iPhone Duo。それぞれ日・英・越 × 文字の大きさ 1・1.353）:
- `STATUSBAR`: 直したあと0件（直す前の全部の流しでは、iPad 横で168件）。
- `COLLIDE`・`SHRUNK`・`ERROR`・`MISSING`: 0件。前回の「番組を追加の題の下に横の列がもぐる」5件は、点検の直しで出なくなった。
- 「…」で切れるのは、わざと長くした名前（番組・回・子フォルダ・URL）だけ。ほかに Duo の英語で「Search by title, show, or description」が2件出たが、文字を入れたあと隠れている検索欄の案内の字で、見えていない（誤検出）。
- iPad 横の大きい文字・英語で、点検が1時間止まったまま進まないことが1回あった。流し直すと通った。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 182件合格。
- スクリーンショットを撮り直した（iPad の再生画面の上の時刻、Duo の右の列の時計が読めるようになった）。デスクトップの `osmPod-2.0.0-screenshots` を差し替え。

### 2026-12-26 実機で確認（利用者）

iPhone と iPad の実機（Release 版、`flutter run` で入れた）で、ステータスバーの時刻と電池が読めるようになったことを確かめた（シートを開いたとき、iPad 横の2ペイン）。

## 2026-12-26 設定の並び・「再生スキッフ」・お気に入りと再生済み・増えるフォルダ（利用者の指摘。Flutter 版だけ）

1. **設定の並び**（Swift 版から変えた）
   - 「再生とデータ」（開閉）→「データ管理」→「データの管理」の深さをやめた。設定のいちばん上の段に「再生」（再生オプションのページへ直接。ページの題も「再生」）を置き、その下に「データ」の段を作って「iCloud 同期」「登録済みの番組を管理」「バックアップと削除」を並べた。間のページ（`DataManagementGroupPage`）は消した。
   - 「バックアップと削除」（元の「データの管理」）: JSON の読み込み → 選んだものへの操作（書き出し・フォルダの一括削除。選んだ件数を右に出す）→ フォルダの一覧 → 番組の一覧 → 購入状態に戻す、の順。「すべて選択／解除」の別の段をやめ、フォルダの一覧の先頭に「すべてのフォルダ」、番組の一覧の先頭に「すべての番組」を置いた（押すと全部選ぶ／全部外す。✓ で今の状態が分かる）。
2. **「再生スキップ」が「再生スキッフ」に見える**
   - 原因: 短い題の折り返し（`BalancedText`）が字の間に入れる幅ゼロの印（U+200B・U+2060）にも、負の字間（本文 -0.43）がかかっていた。行の幅が印の数だけ実際より狭く測られ、行の最後の字の右側が切れていた（「プ」の丸、「時間」の「間」、「する」の「る」）。`BalancedText` を使う短い題すべてに起きていた。
   - 直し: 印にだけ字間をかけない（`lineBreakSpan`）。シミュレータで描き比べ、元の `Text` と同じ幅で切れないことを確かめた。
   - 再発防止: テスト（印を入れても1行の幅が元の文と同じ。直す前は落ちる）と、文字の点検の `NARROW`（印を入れた文が元の文より狭い）。幅ゼロの文字を使っているのは `BalancedText` だけ。
3. **再生済みを隠しても、お気に入り（⭐️）の回は隠さない**（Swift 版は隠していた）。注記に「お気に入りにしたエピソードは、再生済みでも隠しません。」を足した。
4. **同じフォルダが増えないようにした**（利用者の決定: 読み込みでは同じ名前を全部まとめる・今ある重複も起動時にまとめる）
   - 同じとみなすもの（`FolderMerge.find`）: 同じ階層で同じ名前。ルートの既定フォルダ（お気に入り・あとで聴く・学習用・インポート）は、言語違い（「Favorites」「お気に入り」「Yêu thích」）、英語の単数形「Favorite」、「名前 (2)」も同じ。
   - 読み込み: 同じフォルダがあればそれへ足す（「名前 (2)」を作らない。今ある並びとアイコンは変えない）。同じバックアップを何度読み込んでも増えない。
   - iCloud 同期: 同じ判定にした（言語が違う端末からの分でも増えない）。
   - 起動時: ルートの既定フォルダが種類ごとに2つ以上あれば、1つにまとめる（`FolderMerge.mergeDuplicateDefaultFolders`）。残すのはお気に入りの印のあるもの → 「(n)」の無い名前 → 並びが前のもの。中の番組・回・子フォルダ（同じ名前の子はさらにまとめる）・お気に入りのショートカットは残す方へ移す。残した名前に「 (n)」が付いていれば外す。

確かめたこと: `flutter analyze` 問題なし、`flutter test` 187件合格（1回目に、前から時々落ちる `add_show_screen_test.dart` の「プレビュー…」が1回落ちた。単独で3回・変更前でも通る）。
- スクリーンショット: iPhone 6.9 インチ（Pro Max）は App Store で大きさが無効と言われたので、iPhone 18 Pro（6.3 インチ、1206×2622）で撮り直した。iPad の横向き（2752×2064）も足した（`SHOT_LANDSCAPE=true tool/store_screenshots.sh …`。テストが端末を横に回し、撮ったあとスクリプトが絵を横長に回す）。
- 文字の点検を全部流し直した（iPhone 2つの大きさ・iPad 縦横・iPhone Duo × 日英越 × 文字の大きさ2つ）: `NARROW`・`STATUSBAR`・`COLLIDE`・`SHRUNK`・`ERROR`・`MISSING` は0件。「…」で切れるのは、わざと長くした名前と、前と同じ隠れた検索欄の案内の字だけ。
- iPhone と iPad の実機に入れた（Release、`devicectl` で上書き。データは残る）。

### 2026-12-26 実機で確認（利用者）

設定の新しい並び・字の右端が切れる件・お気に入りを隠さない件・既定フォルダがまとまる件が、iPhone と iPad の実機で期待どおりだった。

## 2026-12-26 申請用のビルド 2.0.0 (2)

- `pubspec.yaml` を `2.0.0+2` にし、`flutter build ipa --flavor prod` で作った（2.0.0 (1) はアップロード済みのため番号を上げた）。IPA の中を確かめた: Bundle ID `com.osamushikubo.osmPod`、表示名 osmPod、2.0.0 (2)、共有拡張も 2.0.0 (2)、`ITSAppUsesNonExemptEncryption` は false、`get-task-allow` は false、iCloud キー値は本番の識別子。
- アップロードは利用者が Xcode の Organizer から行う。
