// 生成ファイル。手で直さない。`python3 -I tool/import_strings.py` で作り直す。
// 正は Swift 版 `Services/LocalizedStrings.swift` と `PrivacyText`（SettingsView.swift）。
// ignore_for_file: unnecessary_brace_in_string_interps, non_constant_identifier_names

part of 'app_strings.dart';

mixin _GeneratedStrings on _StringsBase {
  String get done => _t("完了", "Done", "Xong");
  String get cancel => _t("キャンセル", "Cancel", "Hủy");
  String get ok => "OK";
  String get delete => _t("削除", "Delete", "Xóa");
  String get save => _t("保存", "Save", "Lưu");
  String get close => _t("閉じる", "Close", "Đóng");
  String get search => _t("検索", "Search", "Tìm kiếm");
  String get ascending => _t("昇順", "Ascending", "Tăng dần");
  String get selectAll => _t("すべて選択", "Select All", "Chọn tất cả");
  String get deselectAll => _t("選択を解除", "Deselect All", "Bỏ chọn tất cả");
  String get error => _t("エラー", "Error", "Lỗi");
  String get register => _t("登録", "Register", "Đăng ký");
  String get create => _t("作成", "Create", "Tạo");
  String get ascending_on => _t("オン（昇順）", "On (Ascending)", "Bật (Tăng dần)");
  String get ascending_off =>
      _t("オフ（降順）", "Off (Descending)", "Tắt (Giảm dần)");
  String get appTitle => "osmPod";
  String get addShow => _t("番組を追加", "Add Show", "Thêm chương trình");
  String get createFolder => _t("フォルダを作成", "Create Folder", "Tạo thư mục");
  String get addEpisodeToFolder =>
      _t("エピソードをフォルダに追加", "Add Episodes to Folder", "Thêm tập vào thư mục");
  String get settings => _t("設定", "Settings", "Cài đặt");
  String get planManagementMenu =>
      _t("プラン管理", "Plan Management", "Quản lý gói");
  String get help => _t("ヘルプ", "Help", "Trợ giúp");
  String get menuLabel => _t("メニュー", "Menu", "Menu");
  String get updateShowMetadataShort =>
      _t("番組情報を更新", "Update Shows", "Cập nhật");
  String get addEpisodeToFolderShort =>
      _t("エピソード追加", "Add Episodes", "Thêm tập");
  String get randomModeOn =>
      _t("ランダム再生オン", "Random Play On", "Phát ngẫu nhiên: Bật");
  String get randomModeOff =>
      _t("ランダム再生オフ", "Random Play Off", "Phát ngẫu nhiên: Tắt");
  String get skipToNextEpisode =>
      _t("次のエピソードへスキップ", "Skip to Next Episode", "Chuyển sang tập tiếp theo");
  String get noFoldersYet =>
      _t("フォルダがまだありません", "No Folders Yet", "Chưa có thư mục");
  String get noFoldersDescription => _t(
    "まずは右上のメニュー（⋯）から「番組を追加」を選んでください。",
    "Please select \"Add Show\" from the menu (⋯) in the upper right.",
    "Vui lòng chọn \"Thêm chương trình\" từ menu (⋯) ở góc trên bên phải.",
  );
  String get searchPrompt => _t(
    "タイトル・番組名・概要で検索",
    "Search by title, show, or description",
    "Tìm theo tiêu đề, chương trình hoặc mô tả",
  );
  String get defaultFolderFavorites => _t("お気に入り", "Favorites", "Yêu thích");
  String get defaultFolderListenLater =>
      _t("あとで聴く", "Listen Later", "Nghe sau");
  String get defaultFolderStudy => _t("学習用", "For Study", "Học tập");
  String get defaultFolderImport => _t("インポート", "Import", "Nhập");
  String get untitledShow =>
      _t("無題の番組", "Untitled Show", "Chương trình chưa đặt tên");
  String get untitledEpisode =>
      _t("無題のエピソード", "Untitled Episode", "Tập chưa đặt tên");
  String get helpVersionFormat =>
      _t("バージョン %@ (%@)", "Version %@ (%@)", "Phiên bản %@ (%@)");
  String get helpTAddTitle => _t("番組を追加する", "Add a show", "Thêm chương trình");
  String get helpTAdd1 => _t(
    "⋯ の「${addShow}」をタップ",
    "Tap \"${addShow}\" in ⋯",
    "Chạm \"${addShow}\" trong ⋯",
  );
  String get helpTAdd2 =>
      _t("番組名かムードで探す", "Search by name or mood", "Tìm theo tên hoặc tâm trạng");
  String get helpTAdd3 =>
      _t("結果をタップして追加", "Tap a result to add it", "Chạm kết quả để thêm");
  String get helpTRssTitle => _t("RSS で追加する", "Add by RSS", "Thêm bằng RSS");
  String get helpTRss1 => _t(
    "番組の追加画面で RSS の URL を入力",
    "Enter the RSS URL on the add screen",
    "Nhập URL RSS ở màn hình thêm",
  );
  String get helpTRss2 => _t(
    "Safari の共有から osmPod を選んでも取り込める",
    "Or choose osmPod from Share in Safari",
    "Hoặc chọn osmPod từ Chia sẻ trong Safari",
  );
  String get helpTAiTitle => _t(
    "Google AI で番組を探す",
    "Find shows with Google AI",
    "Tìm chương trình bằng Google AI",
  );
  String get helpTAi1 => _t(
    "番組の追加画面から Google AI で探す",
    "Search with Google AI from the add screen",
    "Tìm bằng Google AI từ màn hình thêm",
  );
  String get helpTAi2 => _t(
    "提案された RSS の URL をコピー",
    "Copy the suggested RSS URLs",
    "Sao chép các URL RSS được đề xuất",
  );
  String get helpTAi3 =>
      _t("クリップボードから取り込む", "Import from the clipboard", "Nhập từ bộ nhớ tạm");
  String get helpTFolderTitle =>
      _t("フォルダで整理する", "Organize with folders", "Sắp xếp bằng thư mục");
  String get helpTFolder1 => _t(
    "⋯ の「${createFolder}」をタップ",
    "Tap \"${createFolder}\" in ⋯",
    "Chạm \"${createFolder}\" trong ⋯",
  );
  String get helpTFolder2 => _t(
    "番組をドラッグして並べ替える",
    "Drag shows to reorder",
    "Kéo chương trình để sắp xếp",
  );
  String get helpTSortTitle => _t("並びを変える", "Change the order", "Đổi thứ tự");
  String get helpTSort1 => _t(
    "ツールバーの並び替えメニューをタップ",
    "Tap the sort menu in the toolbar",
    "Chạm menu sắp xếp trên thanh công cụ",
  );
  String get helpTSearchTitle => _t("エピソードを探す", "Find an episode", "Tìm tập");
  String get helpTSearch1 => _t(
    "画面上部の検索バーに入力",
    "Type in the search bar at the top",
    "Nhập vào thanh tìm kiếm ở trên cùng",
  );
  String get helpTPlayTitle =>
      _t("再生画面を開く", "Open the player", "Mở trình phát");
  String get helpTPlay1 => _t(
    "再生中に画面下のミニプレーヤーをタップ",
    "While playing, tap the mini player at the bottom",
    "Khi đang phát, chạm trình phát mini ở dưới cùng",
  );
  String get helpTRandomTitle =>
      _t("おまかせで再生する", "Play at random", "Phát ngẫu nhiên");
  String get helpTRandom1 => _t(
    "ヘッダーのシャッフルをタップ",
    "Tap shuffle in the header",
    "Chạm trộn bài ở đầu màn hình",
  );
  String get helpTRandom2 => _t(
    "除く番組は再生オプションで選ぶ",
    "Choose excluded shows in the playback options",
    "Chọn chương trình loại trừ trong tùy chọn phát",
  );
  String get helpTShakeTitle => _t("聞き直す", "Listen again", "Nghe lại");
  String get helpTShake1 =>
      _t("端末を振ると巻き戻す", "Shake the device to rewind", "Lắc máy để tua lại");
  String get helpTShake2 => _t(
    "秒数は再生オプションで選ぶ",
    "Choose the seconds in the playback options",
    "Chọn số giây trong tùy chọn phát",
  );
  String get helpTStallTitle =>
      _t("再生が始まらないとき", "If playback doesn't start", "Khi không phát được");
  String get helpTStall1 => _t(
    "「${waitingForConnectionShort}」：電波が戻ると、自動で読み込み直して再生します",
    "\"${waitingForConnectionShort}\": osmPod reloads and resumes automatically when the signal returns",
    "\"${waitingForConnectionShort}\": osmPod tự tải lại và phát tiếp khi có sóng",
  );
  String get helpTStall2 => _t(
    "「${sourceSlowShort}」（亀のアイコン）：番組の配信元からの読み込みが遅い状態です。エピソードをダウンロードしてから聞くと確実です",
    "\"${sourceSlowShort}\" (tortoise icon): the podcast's server is sending audio slowly. Download the episode first to play it reliably",
    "\"${sourceSlowShort}\" (biểu tượng con rùa): máy chủ của podcast gửi âm thanh chậm. Tải tập về trước để phát ổn định",
  );
  String get helpTStall3 => _t(
    "しばらくしても再生できないときは停止して、画面に理由を表示します。▶︎ でもう一度試せます",
    "If it still can't play after a while, playback stops and the reason is shown. Tap ▶︎ to try again",
    "Nếu vẫn không phát được sau một lúc, ứng dụng sẽ dừng và hiện lý do. Chạm ▶︎ để thử lại",
  );
  String get helpTBackupTitle => _t(
    "ライブラリを書き出す・取り込む",
    "Export or import your library",
    "Xuất hoặc nhập thư viện",
  );
  String get helpTBackup1 => _t(
    "「${settings}」の「${dataManagementGroup}」を開く",
    "Open \"${dataManagementGroup}\" in \"${settings}\"",
    "Mở \"${dataManagementGroup}\" trong \"${settings}\"",
  );
  String get helpTPlanTitle =>
      _t("プランを確かめる", "Check your plan", "Kiểm tra gói");
  String get helpTPlan1 => _t(
    "⋯ の「${planManagementMenu}」をタップ",
    "Tap \"${planManagementMenu}\" in ⋯",
    "Chạm \"${planManagementMenu}\" trong ⋯",
  );
  String get waitingForConnection => _t(
    "接続待ち…電波の良い場所で再開します",
    "Waiting for connection… resumes when the signal returns",
    "Đang chờ kết nối… sẽ phát tiếp khi có sóng",
  );
  String get waitingForConnectionShort =>
      _t("接続待ち…", "Waiting for connection…", "Đang chờ kết nối…");
  String get sourceSlow => _t(
    "配信元からの読み込みが遅いようです。ダウンロードしてから聞くと確実です",
    "The podcast's server is sending audio slowly. Downloading the episode first is more reliable.",
    "Máy chủ của podcast đang gửi âm thanh chậm. Tải tập về trước sẽ ổn định hơn.",
  );
  String get sourceSlowShort =>
      _t("配信元が遅い…", "Server is slow…", "Máy chủ chậm…");
  String get playbackStoppedStalled => _t(
    "音声を読み込めないため停止しました。少し時間をおくか、ダウンロードしてからお試しください",
    "Stopped because the audio couldn't be loaded. Try again later, or download the episode first.",
    "Đã dừng vì không tải được âm thanh. Hãy thử lại sau hoặc tải tập về trước.",
  );
  String get playbackStoppedStalledShort =>
      _t("読み込めず停止", "Stopped: couldn't load", "Đã dừng: không tải được");
  String get playbackStoppedSlow => _t(
    "配信元からの読み込みが遅すぎるため停止しました。ダウンロードしてから聞くと確実です",
    "Stopped because the podcast's server is too slow. Downloading the episode first is more reliable.",
    "Đã dừng vì máy chủ của podcast quá chậm. Tải tập về trước sẽ ổn định hơn.",
  );
  String get playbackStoppedSlowShort =>
      _t("配信元が遅く停止", "Stopped: server too slow", "Đã dừng: máy chủ quá chậm");
  String get searchClear => _t("検索をやめる", "Clear search", "Xóa tìm kiếm");
  String get startupStart => _t("はじめる", "Get started", "Bắt đầu");
  String get startupDontShowAgain =>
      _t("次回から表示しない", "Don't show again", "Không hiện lại");
  String get startupSettingsGroup => _t("案内", "Guides", "Hướng dẫn");
  String get startupSetting =>
      _t("スタートアップ画面", "Startup screen", "Màn hình khởi động");
  String get usageSetting => _t("使い方画面", "How-to screen", "Màn hình cách dùng");
  String get usageTitle => _t("使い方", "How to use", "Cách dùng");
  String get usageGoHome => _t("ホーム画面へ", "Go to Home", "Về màn hình chính");
  String get usageCopyBody => _t(
    "Google の AI モードで答えが出たら、画面の下のほうにあるコピーボタンをタップしてください。下の画像の赤い矢印と TAP! が指している、左端の重なった2つの四角です。\n\nコピーできたら osmPod に戻り、「クリップボードを読み取る」を押してください。",
    "When Google's AI Mode shows an answer, tap the Copy button near the bottom of the screen — the leftmost icon of two overlapping squares, marked TAP! with a red arrow.\n\nAfter copying, come back to osmPod and tap \"Read Clipboard\".",
    "Khi AI Mode của Google hiện câu trả lời, hãy chạm nút Sao chép ở phía dưới màn hình — biểu tượng ngoài cùng bên trái gồm hai hình vuông chồng lên nhau, có mũi tên đỏ và chữ TAP!.\n\nSau khi sao chép, hãy quay lại osmPod và chạm \"Đọc clipboard\".",
  );
  String get usageCopyImageLabel => _t(
    "AIモードのコピーボタン（赤い矢印と TAP!）",
    "Copy button in AI Mode (red arrow and TAP!)",
    "Nút sao chép trong AI Mode (mũi tên đỏ và TAP!)",
  );
  String get helpIntro => _t(
    "ポッドキャストをひとつのライブラリで聴くアプリです。",
    "Listen to your podcasts in one library.",
    "Nghe podcast trong một thư viện.",
  );
  String get settingsGroupDisplay =>
      _t("表示と操作", "Display and controls", "Hiển thị và thao tác");
  String get settingsGroupPlayback =>
      _t("再生とデータ", "Playback and data", "Phát và dữ liệu");
  String get updateShowMetadata => _t(
    "番組情報を更新",
    "Update Show Information",
    "Cập nhật thông tin chương trình",
  );
  String get shakeRewindDuration => _t(
    "シェイクで巻き戻す時間",
    "Shake to Rewind Duration",
    "Thời gian tua lại khi lắc",
  );
  String get dataManagement =>
      _t("データの管理", "Data Management", "Quản lý dữ liệu");
  String get shakeRewindFooter => _t(
    "端末を振ると、再生位置が指定した秒数だけ戻ります。",
    "Shaking the device rewinds playback by the specified number of seconds.",
    "Lắc thiết bị sẽ tua lại theo số giây đã chỉ định.",
  );
  String get dataManagementFooter => _t(
    "バックアップのエクスポート、リストアのインポート、一括削除が行えます。",
    "Export backups, import restores, and delete items in bulk.",
    "Xuất bản sao lưu, nhập để khôi phục và xóa hàng loạt.",
  );
  String get playbackOptions =>
      _t("再生オプション", "Playback Options", "Tùy chọn phát");
  String get dataManagementGroup =>
      _t("データ管理", "Data Management", "Quản lý dữ liệu");
  String get refreshResultTitle =>
      _t("更新結果", "Update Result", "Kết quả cập nhật");
  String get rewindSeconds => _t("巻き戻す秒数", "Rewind Seconds", "Giây tua lại");
  String get languageSection => _t("言語", "Language", "Ngôn ngữ");
  String get languageFooter => _t(
    "アプリの表示言語を変更します。",
    "Changes the display language of the app.",
    "Thay đổi ngôn ngữ hiển thị của ứng dụng.",
  );
  String get dateFormatSection => _t("日付表示", "Date Format", "Định dạng ngày");
  String get showManagementButton => _t(
    "登録済みの番組を管理",
    "Manage Registered Shows",
    "Quản lý chương trình đã đăng ký",
  );
  String get showManagementButtonFooter => _t(
    "登録されている番組の一覧・重複の統合・削除ができます。",
    "View all registered shows, merge duplicates, and delete shows.",
    "Xem danh sách, gộp trùng lặp và xóa chương trình.",
  );
  String get showManagementTitle =>
      _t("番組の管理", "Manage Shows", "Quản lý chương trình");
  String get showManagementNoShows =>
      _t("登録された番組がありません", "No shows registered", "Không có chương trình nào");
  String get showManagementMergeButton =>
      _t("重複を統合", "Merge Duplicates", "Gộp trùng lặp");
  String get showManagementMergeAllButton =>
      _t("すべての重複を統合", "Merge All Duplicates", "Gộp tất cả trùng lặp");
  String get showManagementMergeResultTitle =>
      _t("統合完了", "Merge Complete", "Gộp xong");
  String get showManagementMergeAllConfirm => _t(
    "同じタイトルの番組をすべて1つずつにまとめます。エピソードは統合され、同じ内容の重複エピソードは削除されます。",
    "Merge every duplicate show title into a single show. Episodes will be combined and identical duplicates removed.",
    "Gộp mọi chương trình trùng tiêu đề. Các tập trùng sẽ bị xóa.",
  );
  String get showManagementDuplicateGroupsSection =>
      _t("重複している番組", "Duplicate Shows", "Chương trình trùng lặp");
  String get showManagementDuplicateRowHint => _t(
    "同じタイトルの番組があります",
    "This show has duplicate titles",
    "Chương trình này trùng tiêu đề",
  );
  String get exportSelected =>
      _t("選択項目をエクスポート", "Export Selected", "Xuất đã chọn");
  String get importJSON => _t("JSON をインポート", "Import JSON", "Nhập JSON");
  String get fetchingFeeds =>
      _t("フィードを取得しています…", "Fetching feeds…", "Đang tải nguồn...");
  String get deleteFoldersBulk =>
      _t("フォルダを一括削除", "Delete Folders", "Xóa thư mục");
  String get resetToPurchaseState =>
      _t("購入状態に戻す", "Reset to Factory", "Đặt lại về ban đầu");
  String get resetToPurchaseStateMessage => _t(
    "ライブラリ、ダウンロード、取込ファイル、ファイルブックマーク、画像キャッシュ、共有一時データ、対象設定を削除します。iCloudの選択をオンにした場合はクラウド同期データも削除します。この操作は取り消せません。",
    "This deletes the library, downloads, imported files, file bookmarks, image cache, share temporary data, and app preferences. If the iCloud option is on, cloud sync data is also deleted. This cannot be undone.",
    "Thao tác này xóa thư viện, tệp tải/nhập, bookmark tệp, bộ nhớ đệm ảnh, dữ liệu chia sẻ tạm và cài đặt app. Nếu bật tùy chọn iCloud, dữ liệu đồng bộ đám mây cũng bị xóa. Không thể hoàn tác.",
  );
  String get dataManagementDeleteFooter => _t(
    "フォルダ削除は配下も対象です。Factory Resetは端末データを消去します。クラウド同期データの削除は上のスイッチで選べます。",
    "Deleting a folder also deletes its subfolders. Factory Reset erases on-device data; use the switch above to choose whether to delete cloud sync data.",
    "Xóa thư mục cũng xóa thư mục con. Factory Reset xóa dữ liệu trên thiết bị; dùng công tắc trên để chọn xóa dữ liệu đồng bộ đám mây.",
  );
  String get foldersSection => _t("フォルダ", "Folders", "Thư mục");
  String get showsSection =>
      _t("番組（すべての登録）", "Shows (All)", "Chương trình (Tất cả)");
  String get confirmDelete => _t("削除の確認", "Confirm Delete", "Xác nhận xóa");
  String get iCloudSyncDeletionRiskNote => _t(
    "iCloud 同期が有効です。削除前の古いデータが残る他の端末が同期すると、削除した内容が復活することがあります。心配な場合は他の端末でも同期してから削除してください。",
    "iCloud sync is on. If another device still has the older data, syncing it later may bring the deleted items back. If that matters, sync your other devices first.",
    "Đồng bộ iCloud đang bật. Nếu thiết bị khác còn dữ liệu cũ, việc đồng bộ sau đó có thể làm mục đã xóa xuất hiện lại. Nếu cần, hãy đồng bộ các thiết bị khác trước.",
  );
  String get cloudSync => _t("iCloud 同期", "iCloud Sync", "Đồng bộ iCloud");
  String get cloudSyncSectionFooter => _t(
    "iCloud を使って複数端末でデータを自動同期できます。",
    "Automatically sync data across devices using iCloud.",
    "Tự động đồng bộ dữ liệu qua các thiết bị bằng iCloud.",
  );
  String get cloudSyncEnable =>
      _t("iCloud 同期", "iCloud Sync", "Đồng bộ iCloud");
  String get cloudSyncEnableFooter => _t(
    "同じ Apple ID でサインインした iPhone・iPad 間で、番組・フォルダ・再生状態を自動的に同期します。",
    "Automatically syncs shows, folders, and playback state between iPhone and iPad signed in with the same Apple ID.",
    "Tự động đồng bộ chương trình, thư mục và trạng thái phát giữa iPhone và iPad đăng nhập cùng Apple ID.",
  );
  String get cloudSyncUnavailable => _t(
    "iCloud が利用できません。設定アプリで iCloud にサインインしてください。",
    "iCloud is not available. Please sign in to iCloud in the Settings app.",
    "iCloud không khả dụng. Vui lòng đăng nhập iCloud trong ứng dụng Cài đặt.",
  );
  String get cloudSyncLastSync => _t("最終同期", "Last Synced", "Đồng bộ lần cuối");
  String get cloudSyncNeverSynced =>
      _t("まだ同期されていません", "Not yet synced", "Chưa được đồng bộ");
  String get cloudSyncNow => _t("今すぐ同期", "Sync Now", "Đồng bộ ngay");
  String get cloudSyncFooter => _t(
    "アプリが起動・復帰したときに自動で確認し、バックグラウンドに移行したときにアップロードします。",
    "Automatically checks on launch and foreground, and uploads when moving to the background.",
    "Tự động kiểm tra khi khởi động và khi trở về nền trước, tải lên khi chuyển sang nền sau.",
  );
  String get addShowMethodSection => _t("追加方法", "How to Add", "Cách thêm");
  String get addShowMethodInApp =>
      _t("アプリ内で探す", "Search in App", "Tìm trong app");
  String get addShowMethodGoogleAI =>
      _t("Google AIで探す", "Search with Google AI", "Tìm bằng Google AI");
  String get addShowMethodDirectRSS =>
      _t("RSSを直接入力", "Enter RSS Directly", "Nhập RSS trực tiếp");
  String get addShowMethodDirectRSSFooter => _t(
    "iTunesにない番組や、すでにRSS URLがわかっている場合に使います。",
    "Use when the show isn't on iTunes or you already have the RSS URL.",
    "Dùng khi chương trình không có trên iTunes hoặc bạn đã có URL RSS.",
  );
  String get addShowMethodLocalFiles =>
      _t("ファイルを読み込む", "Import Files", "Nhập tệp");
  String get localFilesShowTitle => _t("ローカルファイル", "Local Files", "Tệp cục bộ");
  String get localFilesFolderButton => _t(
    "フォルダを番組として登録",
    "Register Folder as Show",
    "Đăng ký thư mục làm chương trình",
  );
  String get localFilesPickerButton =>
      _t("ファイルを個別に選択", "Select Individual Files", "Chọn tệp riêng lẻ");
  String get localFilesNoAudioFound => _t(
    "音声ファイルが見つかりませんでした",
    "No audio files found in folder",
    "Không tìm thấy tệp âm thanh trong thư mục",
  );
  String get localFilesFooter => _t(
    "「フォルダを番組として登録」: 端末内のフォルダなら音声ファイルを1つ選ぶか、フォルダ自体を選べます。Dropboxなどクラウドの場合は、フォルダ内で「…」→「選択」→「すべてを選択」→「開く」で全ファイルを選んでください。ファイルはコピーされず、再生時に元の場所からアクセスします。",
    "\"Register Folder as Show\": For on-device folders, pick any one audio file or the folder itself. For Dropbox and other cloud storage, open the folder, tap \"…\" → \"Select\" → \"Select All\", then \"Open\". Files are not copied — accessed at playback time.",
    "\"Đăng ký thư mục làm chương trình\": Với thư mục trên thiết bị, chọn một tệp âm thanh hoặc thư mục. Với Dropbox, nhấn \"…\" → \"Chọn\" → \"Chọn tất cả\" → \"Mở\". Tệp không sao chép.",
  );
  String get discoverShowsFooter => _t(
    "番組名・キーワード・ムードから検索。タップで最新エピソードをプレビューしてから追加できます。",
    "Search by show name, topic, or mood. Tap a result to preview the latest episode before adding.",
    "Tìm theo tên, chủ đề hoặc tâm trạng. Nhấn để xem trước tập mới nhất rồi thêm.",
  );
  String get discoverSearchPlaceholder =>
      _t("番組名・キーワード", "Show name or topic", "Tên hoặc chủ đề");
  String get discoverSearchFooter => _t(
    "例：「英語 初心者」「ビジネス」「真夜中」など、聴きたいイメージで検索できます。",
    "Try topics like \"beginner English,\" \"business,\" or \"late night.\"",
    "Thử \"tiếng Anh cơ bản,\" \"kinh doanh,\" \"đêm khuya,\" v.v.",
  );
  String get discoverMoodsSection =>
      _t("ムードから探す", "Browse by Mood", "Theo tâm trạng");
  String get discoverMoodEnglish => _t("英語", "English", "Tiếng Anh");
  String get discoverMoodBusiness => _t("ビジネス", "Business", "Kinh doanh");
  String get discoverMoodNews => _t("ニュース", "News", "Tin tức");
  String get discoverMoodComedy => _t("お笑い", "Comedy", "Hài hước");
  String get discoverMoodTrueCrime => _t("ミステリー", "True Crime", "Tội phạm");
  String get discoverMoodRelax => _t("リラックス", "Relax", "Thư giãn");
  String get discoverTodayPick => _t("今日の1本", "Today's Pick", "Gợi ý hôm nay");
  String get discoverAnotherPick => _t("別の番組", "Another", "Khác");
  String get discoverPreviewShow => _t("プレビュー", "Preview", "Xem trước");
  String get discoverPreviewTitle =>
      _t("番組プレビュー", "Show Preview", "Xem trước chương trình");
  String get discoverLatestEpisode =>
      _t("最新エピソード", "Latest Episode", "Tập mới nhất");
  String get discoverAddShow =>
      _t("この番組を追加", "Add This Show", "Thêm chương trình");
  String get discoverAddingShow => _t("追加中…", "Adding…", "Đang thêm…");
  String get discoverRelatedShows =>
      _t("似た番組", "Similar Shows", "Chương trình tương tự");
  String get shareImportTitle =>
      _t("共有から取り込む", "Import from Share", "Nhập từ Chia sẻ");
  String get shareImportFooter => _t(
    "Safariなどで「共有」→ osmPod を選ぶと、RSSのURLをまとめて追加できます。初回は共有シートの「編集」で osmPod をオンにしてください（App Group の設定は不要です）。",
    "In Safari, tap Share → osmPod to import RSS URLs. On first use, enable osmPod in the Share sheet’s Edit list (no App Group setup required).",
    "Trong Safari, Chia sẻ → osmPod để nhập URL RSS. Lần đầu bật osmPod trong Chỉnh sửa (không cần App Group).",
  );
  String get shareImportAdd => _t("追加", "Add", "Thêm");
  String get discoverAlreadyRegistered =>
      _t("登録済み", "Already Added", "Đã thêm");
  String get discoverLoadingPreview =>
      _t("エピソードを読み込み中…", "Loading episode…", "Đang tải tập…");
  String get discoverNoEpisodePreview => _t(
    "エピソード情報を取得できませんでした",
    "Could not load episode info",
    "Không tải được thông tin tập",
  );
  String get discoverScanClipboard =>
      _t("クリップボードを読み取る", "Read Clipboard", "Đọc clipboard");
  String get discoverNoURLsInClipboard => _t(
    "クリップボードにURLが見つかりません",
    "No URLs found on clipboard",
    "Không tìm thấy URL trên clipboard",
  );
  String get discoverBatchImportTitle =>
      _t("RSSをまとめて取り込む", "Import RSS URLs", "Nhập nhiều URL RSS");
  String get discoverBatchImportFooter => _t(
    "ボタンを押したときだけクリップボードを読み取ります。URLを抽出した後、RSS取得先を確認してから通信します。",
    "The clipboard is read only when you tap the button. After URLs are extracted, you confirm the RSS destinations before any connection.",
    "Clipboard chỉ được đọc khi bạn nhấn nút. Sau khi trích xuất URL, bạn xác nhận đích RSS trước khi kết nối.",
  );
  String get discoverLoadingFeeds =>
      _t("フィードを確認中…", "Checking feeds…", "Đang kiểm tra nguồn…");
  String get discoverRSSFetchConfirmTitle =>
      _t("RSS取得先の確認", "Confirm RSS Connections", "Xác nhận kết nối RSS");
  String get discoverRSSFetchConfirmButton =>
      _t("接続して取得", "Connect and Fetch", "Kết nối và tải");
  String get discoverWithAIButton =>
      _t("Google AIで検索する", "Search with Google AI", "Tìm bằng Google AI");
  String get discoverWithAIWelcome => _t(
    "Googleに聴きたいジャンルや話題を伝えると、ポッドキャスト番組を提案してくれます。RSSのURLをコピーして、下の取り込み機能で追加できます。",
    "Tell Google AI what you want to listen to. It'll suggest podcasts. Copy the RSS URLs and import them below.",
    "Hãy hỏi Google AI về chủ đề muốn nghe. Sao chép URL RSS và nhập bên dưới.",
  );
  String get discoverWithAIQueryLabel => _t(
    "聴きたい内容（任意）",
    "What to listen to (optional)",
    "Chủ đề muốn nghe (tùy chọn)",
  );
  String get discoverWithAIPlaceholder => _t(
    "例：ベトナム情報を優しく教えてくれる番組",
    "e.g. Easy English learning podcasts",
    "Vd: Podcast về thông tin Việt Nam dễ hiểu",
  );
  String get discoverWithAIFooter => _t(
    "SafariでGoogle AIが開きます。番組を見つけたらRSSのURLをコピーしてください。",
    "Google AI opens in Safari. When you find a show, copy its RSS URL.",
    "Google AI mở trong Safari. Tìm thấy chương trình, sao chép URL RSS.",
  );
  String get sendToGoogleConfirmTitle => _t(
    "外部サービスへの送信確認",
    "Confirm Sending to Google",
    "Xác nhận gửi đến Google",
  );
  String get sendToGoogleConfirmSend => _t("送信する", "Send", "Gửi");
  String get pasteToRSSInput =>
      _t("RSS入力へ貼り付け", "Paste into RSS Input", "Dán vào nhập RSS");
  String get pasteToRSSInputFooter => _t(
    "SafariでRSSのURLを1件コピーしたあと、このボタンで「RSSを直接入力」に貼り付けます。",
    "After copying one RSS URL in Safari, tap to paste it into Enter RSS Directly.",
    "Sau khi sao chép một URL RSS trong Safari, nhấn để dán vào Nhập RSS trực tiếp.",
  );
  String get rssFeed => _t("RSSフィード", "RSS Feed", "Nguồn RSS");
  String get showInfoOptional => _t(
    "番組情報（任意）",
    "Show Info (Optional)",
    "Thông tin chương trình (Tùy chọn)",
  );
  String get showInfoFooter => _t(
    "未入力の項目はフィードから自動取得します。",
    "Empty fields will be fetched from the feed.",
    "Các trường trống sẽ được lấy từ nguồn.",
  );
  String get titlePlaceholder => _t("タイトル", "Title", "Tiêu đề");
  String get artworkURLPlaceholder =>
      _t("アートワーク画像URL", "Artwork Image URL", "URL ảnh nghệ thuật");
  String get targetFolder => _t("登録先フォルダ", "Target Folder", "Thư mục đích");
  String get invalidURLError => _t(
    "有効なRSSフィードURLを入力してください。",
    "Please enter a valid RSS feed URL.",
    "Vui lòng nhập URL nguồn RSS hợp lệ.",
  );
  String get searchPodcast =>
      _t("番組を検索", "Search Shows", "Tìm kiếm chương trình");
  String get noSearchResults =>
      _t("検索結果がありません", "No results found", "Không tìm thấy kết quả");
  String get editFolder => _t("フォルダを編集", "Edit Folder", "Chỉnh sửa thư mục");
  String get createSubfolder =>
      _t("サブフォルダを作成", "Create Subfolder", "Tạo thư mục con");
  String get folderName => _t("フォルダ名", "Folder Name", "Tên thư mục");
  String get parentFolder => _t("親フォルダ", "Parent Folder", "Thư mục cha");
  String get icon => _t("アイコン", "Icon", "Biểu tượng");
  String get sortLabel => _t("並び替え", "Sort", "Sắp xếp");
  String get subfoldersSection => _t("サブフォルダ", "Subfolders", "Thư mục con");
  String get episodes => _t("エピソード", "Episodes", "Tập");
  String get date => _t("日付", "Date", "Ngày");
  String get nameLabel => _t("名前", "Name", "Tên");
  String get moveFolderUp => _t("上に移動", "Move Up", "Di chuyển lên");
  String get moveFolderDown => _t("下に移動", "Move Down", "Di chuyển xuống");
  String get rootFolderReorderHint => _t(
    "トップのフォルダは長押しして「上に移動」「下に移動」で並べ替えできます。",
    "Long-press a top-level folder and choose Move Up or Move Down.",
    "Nhấn giữ thư mục gốc rồi chọn Di chuyển lên hoặc xuống.",
  );
  String get noPublishDate =>
      _t("公開日未設定", "No publish date", "Chưa có ngày phát");
  String get favorite => _t("お気に入り", "Favorite", "Yêu thích");
  String get favorited => _t("お気に入り済み", "Favorited", "Đã yêu thích");
  String get hapticFeedback =>
      _t("触覚フィードバック", "Haptic Feedback", "Phản hồi xúc giác");
  String get hapticIntensityLabel => _t("強度", "Intensity", "Cường độ");
  String get soundFeedback =>
      _t("サウンドフィードバック", "Sound Feedback", "Phản hồi âm thanh");
  String get soundVolume => _t("音量", "Volume", "Âm lượng");
  String get playbackState => _t("再生状態", "Playback Status", "Trạng thái phát");
  String get markAsPlayed =>
      _t("再生済みにする", "Mark as Played", "Đánh dấu đã nghe");
  String get markAsUnplayed =>
      _t("未再生にする", "Mark as Unplayed", "Đánh dấu chưa nghe");
  String get playerPaneEmptyTitle =>
      _t("再生していません", "Nothing Playing", "Chưa phát gì");
  String get playerPaneEmptyDescription => _t(
    "左のエピソードを選ぶと、ここに表示されます。",
    "Choose an episode on the left and it appears here.",
    "Chọn một tập ở bên trái để hiển thị tại đây.",
  );
  String get saveToFolder => _t("登録先", "Save to", "Lưu vào");
  String get noFolderSelected =>
      _t("フォルダ未選択", "No folder", "Chưa chọn thư mục");
  String get downloaded => _t("ダウンロード済み", "Downloaded", "Đã tải");
  String get download => _t("ダウンロード", "Download", "Tải xuống");
  String get cloudFilePreparingTitle =>
      _t("クラウドからダウンロード中", "Downloading from Cloud", "Đang tải từ đám mây");
  String get cloudFilePreparingIndeterminate =>
      _t("ダウンロード中…", "Downloading…", "Đang tải xuống…");
  String get cloudFilePreparingStartingPlayback =>
      _t("再生を開始しています…", "Starting playback…", "Đang bắt đầu phát…");
  String get cloudFilePreparingMessage => _t(
    "ファイルを取得しています。完了次第、自動的に再生を開始します。",
    "Fetching the file from cloud storage. Playback will start automatically when ready.",
    "Đang lấy tệp từ đám mây. Phát sẽ tự động bắt đầu khi sẵn sàng.",
  );
  String get cloudFilePreparationTimeout => _t(
    "クラウドからのファイル取得がタイムアウトしました。ネットワーク接続を確認して、もう一度お試しください。",
    "Timed out while fetching the file from cloud storage. Check your network connection and try again.",
    "Hết thời gian chờ khi lấy tệp từ đám mây. Kiểm tra kết nối mạng và thử lại.",
  );
  String get cloudFilePreparationUnreadable => _t(
    "クラウド上のファイルを読み取れませんでした。Dropbox アプリでファイルを開いてから、もう一度お試しください。",
    "Could not read the file from cloud storage. Try opening it in the Dropbox app first, then play again.",
    "Không thể đọc tệp từ đám mây. Hãy thử mở tệp trong ứng dụng Dropbox trước, rồi phát lại.",
  );
  String get repeatPlayback => _t("リピート再生", "Repeat", "Lặp lại");
  String get autoPlaySection =>
      _t("再生終了後", "After Episode Ends", "Sau khi tập kết thúc");
  String get autoPlayNextEpisodeLabel => _t(
    "別のエピソードを自動再生する",
    "Autoplay next episode",
    "Tự động phát tập tiếp theo",
  );
  String get autoPlaySectionFooter => _t(
    "最新エピソードを再生し終えたとき、続けて別のエピソードを自動再生します。",
    "When the latest episode finishes, automatically plays another episode.",
    "Khi tập mới nhất kết thúc, tự động phát tập tiếp theo.",
  );
  String get autoPlayOrderLabel =>
      _t("エピソードの選び方", "Episode selection", "Cách chọn tập");
  String get autoPlayExcludedShowsButton =>
      _t("再生しない番組", "Excluded Shows", "Chương trình không tự động phát");
  String get autoPlayExcludedShowsTitle =>
      _t("再生しない番組", "Excluded Shows", "Chương trình không tự động phát");
  String get autoPlayExcludedShowsDuplicateHint => _t(
    "同じタイトルの番組が複数あります。統合すると一覧がすっきりします。",
    "Some shows share the same title. Merging them will clean up this list.",
    "Một số chương trình trùng tiêu đề. Gộp lại sẽ gọn danh sách hơn.",
  );
  String get autoPlayExcludedShowsFooter => _t(
    "チェックした番組は自動再生の対象から除外されます。",
    "Checked shows will be excluded from autoplay.",
    "Các chương trình đã chọn sẽ bị loại khỏi tự động phát.",
  );
  String get playedEpisodesSection =>
      _t("再生済みエピソード", "Played Episodes", "Tập đã nghe");
  String get skipPlayedLabel => _t("再生スキップ", "Skip Played", "Bỏ qua đã nghe");
  String get hidePlayedLabel => _t("非表示", "Hide", "Ẩn");
  String get skipPlayedEpisodes =>
      _t("再生済みエピソードをスキップ", "Skip Played Episodes", "Bỏ qua tập đã nghe");
  String get skipPlayedEpisodesFooter => _t(
    "過去のエピソードを順番に再生するとき、再生済みのエピソードをスキップします。",
    "Skips already-played episodes when playing through a show or folder in sequence.",
    "Bỏ qua các tập đã nghe khi phát tuần tự chương trình hoặc thư mục.",
  );
  String get hidePlayedEpisodes =>
      _t("再生済みエピソードを非表示", "Hide Played Episodes", "Ẩn tập đã nghe");
  String get hidePlayedEpisodesFooter => _t(
    "ライブラリのエピソード一覧から、再生済みのエピソードを隠します。",
    "Hides already-played episodes from episode lists in the library.",
    "Ẩn các tập đã nghe khỏi danh sách tập trong thư viện.",
  );
  String get jumpToEpisodeListTop =>
      _t("エピソードリストの先頭へ", "Go to top of episode list", "Đến đầu danh sách tập");
  String get jumpToEpisodeListBottom => _t(
    "エピソードリストの末尾へ",
    "Go to bottom of episode list",
    "Đến cuối danh sách tập",
  );
  String get noVisibleEpisodes => _t(
    "表示できるエピソードがありません",
    "No episodes to show",
    "Không có tập nào để hiển thị",
  );
  String get episodeList => _t("エピソード一覧", "Episode List", "Danh sách tập");
  String get removeFromFolder =>
      _t("フォルダから削除", "Remove from Folder", "Xóa khỏi thư mục");
  String get noEpisodes => _t("エピソードがありません", "No Episodes", "Không có tập nào");
  String get noEpisodesDescription => _t(
    "番組を追加するとエピソードが表示されます。",
    "Add a show to see episodes.",
    "Thêm chương trình để xem các tập.",
  );
  String get searchEpisodes =>
      _t("エピソードを検索", "Search Episodes", "Tìm kiếm tập");
  String get addToFolder => _t("フォルダに追加", "Add to Folder", "Thêm vào thư mục");
  String get planManagementTitle =>
      _t("プラン管理", "Plan Management", "Quản lý gói");
  String get planCurrentPlanLabel =>
      _t("現在のプラン", "Current Plan", "Gói hiện tại");
  String get planShowLimitLabel =>
      _t("番組登録の上限", "Show registration limit", "Giới hạn chương trình");
  String get planFolderLimitLabel =>
      _t("フォルダ作成の上限", "Folder creation limit", "Giới hạn thư mục");
  String get planUnlimited => _t("無制限", "Unlimited", "Không giới hạn");
  String get planFreeShowLimitFooterFormat => _t(
    "FREE プランでは番組を最大 %d 件まで登録できます。PREMIUM にアップグレードすると無制限です。",
    "On the FREE plan you can register up to %d shows. Upgrade to PREMIUM for unlimited shows.",
    "Gói FREE cho phép đăng ký tối đa %d chương trình. Nâng cấp PREMIUM để không giới hạn.",
  );
  String get planFreeFolderLimitFooterFormat => _t(
    "FREE プランではフォルダを最大 %d 件まで作成できます。PREMIUM にアップグレードすると無制限です。",
    "On the FREE plan you can create up to %d folders. Upgrade to PREMIUM for unlimited folders.",
    "Gói FREE cho phép tạo tối đa %d thư mục. Nâng cấp PREMIUM để không giới hạn.",
  );
  String get planNoticeTitle => _t("お知らせ", "Notice", "Thông báo");
  String get planProcessing => _t("処理中…", "Processing…", "Đang xử lý…");
  String get planUpgradeButton =>
      _t("PREMIUMにアップグレード", "Upgrade to PREMIUM", "Nâng cấp PREMIUM");
  String get planRestoring => _t("復元中…", "Restoring…", "Đang khôi phục…");
  String get planRestorePurchases =>
      _t("購入を復元", "Restore Purchases", "Khôi phục mua hàng");
  String get planPurchaseSuccess => _t(
    "PREMIUM へのアップグレードが完了しました。",
    "Upgrade to PREMIUM completed.",
    "Đã nâng cấp lên PREMIUM.",
  );
  String get planRestoreSuccess =>
      _t("購入を復元しました。", "Purchases restored.", "Đã khôi phục giao dịch mua.");
  String get planRestoreNothingFound => _t(
    "復元できる購入が見つかりませんでした。",
    "No purchases were found to restore.",
    "Không tìm thấy giao dịch để khôi phục.",
  );
  String get planPurchaseErrorGeneric => _t(
    "購入を完了できませんでした。しばらくしてからもう一度お試しください。",
    "We couldn’t complete the purchase. Please try again in a moment.",
    "Không thể hoàn tất giao dịch. Vui lòng thử lại sau.",
  );
  String get planPurchaseErrorNetwork => _t(
    "通信エラーのため購入を完了できませんでした。接続を確認してからもう一度お試しください。",
    "We couldn’t complete the purchase due to a network issue. Check your connection and try again.",
    "Không thể hoàn tất giao dịch do lỗi mạng. Kiểm tra kết nối và thử lại.",
  );
  String get planPurchaseErrorUnavailable => _t(
    "このストアでは購入を利用できない場合があります。App Store の国または地域をご確認ください。",
    "Purchases may be unavailable in your storefront. Check your App Store country or region.",
    "Giao dịch có thể không khả dụng ở cửa hàng của bạn. Kiểm tra quốc gia/khu vực App Store.",
  );
  String get planDeveloperSectionTitle =>
      _t("開発者メニュー", "Developer", "Nhà phát triển");
  String get planDeveloperTestPlan => _t("テスト用プラン", "Test plan", "Gói thử");
  String get planDeveloperFooter => _t(
    "プランを切り替えると登録・フォルダの上限とアイコン表示が変わります。",
    "Switching plans changes registration limits and the plan icon.",
    "Đổi gói sẽ thay đổi giới hạn và biểu tượng gói.",
  );
  String get planNameFree => "FREE";
  String get planNamePremium => "PREMIUM";
  String get showRegistrationLimitReached => _t(
    "FREE プランではこれ以上番組を登録できません。プラン管理から PREMIUM にアップグレードしてください。",
    "You’ve reached the show limit on the FREE plan. Upgrade to PREMIUM from Plan Management.",
    "Bạn đã đạt giới hạn chương trình trên gói FREE. Hãy nâng cấp PREMIUM trong Quản lý gói.",
  );
  String get folderCreationLimitReached => _t(
    "FREE プランではこれ以上フォルダを作成できません。プラン管理から PREMIUM にアップグレードしてください。",
    "You’ve reached the folder limit on the FREE plan. Upgrade to PREMIUM from Plan Management.",
    "Bạn đã đạt giới hạn thư mục trên gói FREE. Hãy nâng cấp PREMIUM trong Quản lý gói.",
  );
  String get feedParseInvalidURL => _t(
    "有効なHTTP/HTTPSのフィードURLを入力してください。",
    "Please enter a valid HTTP/HTTPS feed URL.",
    "Vui lòng nhập URL nguồn HTTP/HTTPS hợp lệ.",
  );
  String get feedParseInvalidXML => _t(
    "フィードのXML形式が不正です。",
    "The feed XML format is invalid.",
    "Định dạng XML nguồn không hợp lệ.",
  );
  String get feedParseMissingChannelTitle => _t(
    "フィードにチャンネルタイトルが含まれていません。",
    "The feed does not include a channel title.",
    "Nguồn không có tiêu đề kênh.",
  );
  String get downloadInvalidSourceURL => _t(
    "音声URLが不正なためダウンロードできません。",
    "Cannot download because the audio URL is invalid.",
    "Không thể tải vì URL âm thanh không hợp lệ.",
  );
  String get developerModeSection =>
      _t("開発者向け", "Developer", "Dành cho nhà phát triển");
  String get developerModeEnabledMessage => _t(
    "開発者モードを有効にしました",
    "Developer mode enabled",
    "Đã bật chế độ nhà phát triển",
  );
  String get developerModeDisabledMessage => _t(
    "開発者モードを無効にしました",
    "Developer mode disabled",
    "Đã tắt chế độ nhà phát triển",
  );
  String get shareDebugLogButton =>
      _t("再生ログを共有", "Share Playback Log", "Chia sẻ nhật ký phát");
  String get shareDebugLogFooter => _t(
    "ロック画面の再生表示がおかしいなど、不具合に気づいた時点でこのボタンを押すと、直近数時間分の再生関連ログを書き出して共有できます。",
    "If you notice a playback glitch (e.g. the lock screen showing the wrong play/pause state), tap this to export and share the last few hours of playback-related logs.",
    "Nếu bạn gặp sự cố phát lại (ví dụ màn hình khóa hiển thị sai trạng thái phát/tạm dừng), nhấn nút này để xuất và chia sẻ nhật ký phát lại vài giờ gần nhất.",
  );
  String get shareDebugLogFailedMessage => _t(
    "ログの書き出しに失敗しました。",
    "Failed to export the log.",
    "Xuất nhật ký thất bại.",
  );
  String episodeCountLabel(int n) =>
      _t("${n}件のエピソード", "${n} episodes", "${n} tập");
  String secondsLabel(int n) => _t("${n}秒", "${n} sec", "${n} giây");
  String refreshResultMessage({
    required int shows,
    required int updated,
    required int added,
    required int failed,
  }) => _t(
    "番組: ${shows}件を更新\nエピソード更新: ${updated}件\nエピソード追加: ${added}件\n失敗: ${failed}件",
    "Shows: ${shows} updated\nEpisodes updated: ${updated}\nEpisodes added: ${added}\nFailed: ${failed}",
    "Chương trình: ${shows} đã cập nhật\nTập cập nhật: ${updated}\nTập thêm mới: ${added}\nThất bại: ${failed}",
  );
  String showManagementDuplicateCount(int n) => _t(
    "同じタイトルの番組が ${n} 件あります。「重複を統合」で1つにまとめられます。",
    "${n} shows share the same title. Use \"Merge Duplicates\" to combine them into one.",
    "${n} chương trình trùng tiêu đề. Dùng \"Gộp trùng lặp\" để gộp thành một.",
  );
  String showManagementEpisodeCount(int n) =>
      _t("${n}件のエピソード", "${n} episodes", "${n} tập");
  String showManagementDeleteConfirm(String title) => _t(
    "「${title}」を削除します。配下のエピソードもすべて削除されます。この操作は取り消せません。",
    "Delete \"${title}\"? All its episodes will also be deleted. This cannot be undone.",
    "Xóa \"${title}\"? Tất cả tập của nó sẽ bị xóa. Không thể hoàn tác.",
  );
  String showManagementMergeGroupConfirm(String title) => _t(
    "「${title}」の重複を1つにまとめます。エピソードは統合され、同じ内容の重複エピソードは削除されます。",
    "Merge duplicate entries for \"${title}\" into one show. Episodes will be combined and identical duplicates removed.",
    "Gộp các mục trùng \"${title}\" thành một chương trình. Các tập trùng sẽ bị xóa.",
  );
  String showManagementMergeResult(
    String kept, {
    required int removedShows,
    required int moved,
    required int removedEpisodes,
  }) => _t(
    "「${kept}」に統合しました（番組 ${removedShows} 件削除、エピソード ${moved} 件追加、重複 ${removedEpisodes} 件削除）。",
    "Merged into \"${kept}\" (removed ${removedShows} shows, added ${moved} episodes, deleted ${removedEpisodes} duplicate episodes).",
    "Đã gộp vào \"${kept}\" (xóa ${removedShows} chương trình, thêm ${moved} tập, xóa ${removedEpisodes} tập trùng).",
  );
  String showManagementMergeAllResult(int groupCount) => _t(
    "${groupCount} グループの重複を統合しました。",
    "Merged duplicates in ${groupCount} groups.",
    "Đã gộp trùng lặp trong ${groupCount} nhóm.",
  );
  String showManagementFeedSource(String url) =>
      _t("ソース: ${url}", "Source: ${url}", "Nguồn: ${url}");
  String showsSectionWithCount(int count) => _t(
    "番組（すべての登録） (${count})",
    "Shows (All) (${count})",
    "Chương trình (Tất cả) (${count})",
  );
  String showManagementMergeFailed(String detail) => _t(
    "統合に失敗しました: ${detail}",
    "Merge failed: ${detail}",
    "Gộp thất bại: ${detail}",
  );
  String deleteFolderConfirm(int n) => _t(
    "選択した ${n} 件のフォルダを削除します。",
    "Delete ${n} selected folder(s).",
    "Xóa ${n} thư mục đã chọn.",
  );
  String discoverImportSelected(int count) => _t(
    "選択した ${count} 件を追加",
    "Add ${count} Selected",
    "Thêm ${count} đã chọn",
  );
  String searchResultsCount(int n) =>
      _t("検索結果 ${n}件", "Results: ${n}", "Kết quả: ${n}");
  String cloudFilePreparingPercent(int percent) =>
      _t("${percent}% 完了", "${percent}% complete", "${percent}% hoàn thành");
  String addCountToFolder(int n) => _t("${n}件を追加", "Add ${n}", "Thêm ${n}");
  String addCountToFolderTitle(int n) =>
      _t("${n}件をフォルダに追加", "Add ${n} to Folder", "Thêm ${n} vào thư mục");
  String planLimitCountUnit(int n) => _t("${n}件", "${n}", "${n}");
  String feedParseHTTPError(int code) => _t(
    "フィードの取得に失敗しました（HTTPエラー: ${code}）。",
    "Failed to fetch the feed (HTTP error: ${code}).",
    "Không tải được nguồn (lỗi HTTP: ${code}).",
  );
  String feedParseNetworkError(String message) => _t(
    "ネットワークエラーが発生しました: ${message}",
    "A network error occurred: ${message}",
    "Lỗi mạng: ${message}",
  );
  String feedParseMalformedXML(String message) => _t(
    "XMLの解析に失敗しました: ${message}",
    "Failed to parse XML: ${message}",
    "Không phân tích được XML: ${message}",
  );
  String purchaseVerificationFailed(String details) => _t(
    "購入の検証に失敗しました。${details}",
    "Purchase verification failed. ${details}",
    "Xác minh giao dịch thất bại. ${details}",
  );
}

mixin _GeneratedPrivacyText on _StringsBase {
  String get title => _t("プライバシー", "Privacy", "Quyền riêng tư");
  String get linkFooter => _t(
    "データの取得・共有・保存・削除について確認できます。",
    "Review how data is fetched, shared, stored, and deleted.",
    "Xem cách dữ liệu được tải, chia sẻ, lưu và xóa.",
  );
  String get logConfirmTitle => _t(
    "共有するログの内容",
    "Log contents to be shared",
    "Nội dung nhật ký sẽ chia sẻ",
  );
  String get shareLog => _t("確認して共有", "Review and Share", "Xem và chia sẻ");
  String get consentFirstLaunchIntro => _t(
    "はじめに、外部サービスへの送信について確認してください。内容を確認のうえ、同意するかどうかを選んでください。",
    "Before you start, please review how data is sent to external services below, then choose whether to agree.",
    "Trước khi bắt đầu, vui lòng xem cách dữ liệu được gửi đến dịch vụ bên ngoài ở dưới, rồi chọn đồng ý hay không.",
  );
  String get consentSectionHeader => _t(
    "番組検索（iTunes Search API）への送信",
    "Podcast Search (iTunes Search API)",
    "Tìm podcast (iTunes Search API)",
  );
  String get consentFooter => _t(
    "番組を検索するには、検索語と国コードをAppleのiTunes Search APIへ送信することへの同意が必要です。同意しない場合、番組検索とおすすめ表示は利用できませんが、登録済み番組の更新・再生には影響しません。この設定はいつでも変更できます。",
    "Searching for podcasts requires agreeing to send your search term and country code to Apple's iTunes Search API. If you decline, podcast search and recommendations are unavailable, but updating or playing already-registered shows is unaffected. You can change this anytime.",
    "Để tìm podcast, bạn cần đồng ý gửi từ khóa tìm kiếm và mã quốc gia đến iTunes Search API của Apple. Nếu từ chối, tính năng tìm kiếm và gợi ý podcast sẽ không khả dụng, nhưng việc cập nhật/phát các chương trình đã đăng ký không bị ảnh hưởng. Bạn có thể thay đổi cài đặt này bất cứ lúc nào.",
  );
  String get consentStatusGranted => _t(
    "同意済み — 番組検索を利用できます。",
    "Agreed — podcast search is available.",
    "Đã đồng ý — có thể tìm podcast.",
  );
  String get consentStatusDeclined => _t(
    "未同意 — 番組検索は利用できません。",
    "Not agreed — podcast search is unavailable.",
    "Chưa đồng ý — không thể tìm podcast.",
  );
  String get consentAgreeButton => _t("同意する", "Agree", "Đồng ý");
  String get consentDeclineButton => _t("同意しない", "Decline", "Không đồng ý");
  String get consentWithdrawButton =>
      _t("同意を取り消す", "Withdraw consent", "Rút lại đồng ý");
  String get consentRequiredMessage => _t(
    "番組検索を利用するには、iTunes Search APIへの送信に同意してください。設定 > プライバシー、またはヘルプ > プライバシーから変更できます。",
    "To search for podcasts, please agree to sending data to the iTunes Search API. You can change this from Settings > Privacy or Help > Privacy.",
    "Để tìm podcast, vui lòng đồng ý gửi dữ liệu đến iTunes Search API. Bạn có thể thay đổi ở Cài đặt > Quyền riêng tư hoặc Trợ giúp > Quyền riêng tư.",
  );
  String get logContents => _t(
    "直近6時間のosmPodプロセス内ログをテキスト化します。日時、ログ分類、再生・通信・File Provider準備の状態やエラー、番組・エピソードのURLまたは名称がログ文に含まれる場合があります。開発者モードがオンの間に端末内へ保存した、再生の開始・停止・位置の移動の記録（直近200件。きっかけ、画面ロックの状態、音声の出力先の種類）も含みます。共有先は次の画面で選びます。",
    "A text file is created from osmPod process logs for the last 6 hours. It includes timestamps, log categories, playback/network/File Provider preparation status and errors, and may include show or episode URLs or names in log messages. It also includes up to 200 recent records of playback starts, stops, and position changes saved on this device while developer mode is on (what triggered them, whether the device was locked, and the type of audio output). You choose the recipient on the next screen.",
    "Tệp văn bản được tạo từ nhật ký tiến trình osmPod trong 6 giờ gần nhất. Tệp gồm thời gian, loại nhật ký, trạng thái/lỗi phát, mạng, chuẩn bị File Provider và có thể có URL hoặc tên chương trình/tập. Tệp cũng gồm tối đa 200 bản ghi gần nhất về việc bắt đầu, dừng phát và thay đổi vị trí phát, được lưu trên thiết bị khi bật chế độ nhà phát triển (nguyên nhân, trạng thái khóa màn hình, loại đầu ra âm thanh). Bạn chọn nơi nhận ở màn hình tiếp theo.",
  );
}

/// プライバシー画面の本文（Swift は `PrivacyView` の中に直接書いている）。
mixin _GeneratedPrivacyViewText on _StringsBase {
  String get networkTitle => _t(
    "検索・RSS・メディア通信",
    "Search, RSS, and media connections",
    "Tìm kiếm, RSS và kết nối media",
  );
  String get networkBody => _t(
    "番組検索では検索語と国コードをAppleのiTunes Search APIへ送信します。登録時とアプリ起動・復帰後および利用中の自動更新では、登録済みRSS URLへ接続して番組・エピソード情報を取得します。再生音声と番組画像は配信者またはそのCDNから取得され、接続先にはIPアドレス等が伝わります。Google AIは毎回の確認後にSafariで開き、osmPodのサーバーを経由しません。",
    "Podcast search sends the search term and country code to Apple’s iTunes Search API. On registration and automatic refresh after launch/foreground and while in use, the app connects to saved RSS URLs for show and episode data. Audio and artwork are fetched from publishers or their CDNs, which receive connection data such as your IP address. Google AI opens in Safari only after per-use confirmation and does not pass through an osmPod server.",
    "Tìm podcast gửi từ khóa và mã quốc gia đến iTunes Search API của Apple. Khi đăng ký và tự động cập nhật lúc mở/đưa app lên trước và trong khi dùng, app kết nối URL RSS đã lưu. Âm thanh và ảnh được tải từ nhà phát hành hoặc CDN, nơi có thể nhận dữ liệu kết nối như địa chỉ IP. Google AI chỉ mở trong Safari sau xác nhận mỗi lần và không qua máy chủ osmPod.",
  );
  String get iCloudTitle =>
      _t("iCloud KVS同期", "iCloud KVS sync", "Đồng bộ iCloud KVS");
  String get iCloudBody => _t(
    "同期を有効にすると、データ形式version/書出日時、RSS URL、フォルダ名・アイコン・順序・階層と番組/エピソード割当、状態を持つエピソードの番組RSS URL・音声URL・再生済み・再生位置・取得済み時間・新着・お気に入りをAppleのiCloud Key-Value Storeへ保存し、同じApple IDの端末間で同期します。アプリ設定、ダウンロード音声、画像は含めません。",
    "When enabled, Apple iCloud Key-Value Store receives the data-format version/export date, RSS URLs, folder names/icons/order/hierarchy and show/episode assignments, plus each state-bearing episode’s show RSS URL, audio URL, played status, playback position/known duration, new status, and favorite status. It syncs across devices using the same Apple ID. App preferences, downloaded audio, and images are excluded.",
    "Khi bật, Apple iCloud Key-Value Store nhận phiên bản định dạng/ngày xuất, URL RSS, tên/biểu tượng/thứ tự/cấu trúc thư mục và liên kết chương trình/tập; cùng URL RSS chương trình, URL âm thanh, trạng thái đã phát, vị trí/thời lượng đã biết, trạng thái mới và yêu thích của các tập có trạng thái. Dữ liệu đồng bộ giữa thiết bị cùng Apple ID. Không gồm cài đặt app, âm thanh tải xuống hay ảnh.",
  );
  String get filesTitle => _t("ファイルと共有", "Files and sharing", "Tệp và chia sẻ");
  String get filesBody => _t(
    "ユーザーが選んだローカル/クラウドファイルには、セキュリティスコープ付きブックマークを保存して再アクセスします。File Provider（iCloud Drive、Dropbox等）がファイルを準備する際は各事業者の処理が発生します。共有Extensionが受け取ったURLは端末内の名前付きペーストボードへ一時保存し、取込後に消去します。ライブラリJSONと診断ログはユーザーが共有先を選んだ場合だけ外部へ渡ります。",
    "For user-selected local/cloud files, security-scoped bookmarks are stored for later access. File Provider services such as iCloud Drive or Dropbox process files when preparing them. The Share Extension temporarily stores received URLs on a device-only named pasteboard and clears them after import. Library JSON and diagnostic logs leave the app only when you choose a share destination.",
    "Với tệp cục bộ/đám mây do bạn chọn, app lưu bookmark phạm vi bảo mật để truy cập lại. Dịch vụ File Provider như iCloud Drive hoặc Dropbox xử lý tệp khi chuẩn bị. Share Extension tạm lưu URL nhận được trên pasteboard đặt tên trong thiết bị và xóa sau khi nhập. JSON thư viện và nhật ký chẩn đoán chỉ ra ngoài khi bạn chọn nơi chia sẻ.",
  );
  String get retentionTitle =>
      _t("保存期間と削除", "Retention and deletion", "Lưu giữ và xóa");
  String get retentionBody => _t(
    "ライブラリ、設定、ダウンロード、取込ファイル、ブックマークは削除またはFactory Resetまで端末に保持されます。画像キャッシュと共有一時データは必要に応じて消去されます。Factory Resetは端末データを削除し、選択した場合はiCloud KVS上の同期データも削除します。iCloud削除後、古いデータを持つ別端末が再アップロードする可能性があるため、全端末で同期を停止またはリセットしてください。",
    "Library data, preferences, downloads, imported files, and bookmarks remain on device until deleted or Factory Reset. Image cache and share temporary data may be cleared as needed. Factory Reset deletes device data and, if selected, iCloud KVS sync data. A device holding an older copy may upload it again, so disable sync or reset all devices.",
    "Dữ liệu thư viện, cài đặt, tệp tải/nhập và bookmark được giữ trên thiết bị đến khi xóa hoặc Factory Reset. Bộ nhớ đệm ảnh và dữ liệu chia sẻ tạm có thể được dọn. Factory Reset xóa dữ liệu thiết bị và, nếu chọn, dữ liệu đồng bộ iCloud KVS. Thiết bị khác có bản cũ có thể tải lại lên; hãy tắt đồng bộ hoặc đặt lại mọi thiết bị.",
  );
  String get osmPodPolicy => _t(
    "osmPod プライバシーポリシー",
    "osmPod Privacy Policy",
    "Chính sách quyền riêng tư osmPod",
  );
  String get osmPodPolicyFooter => _t(
    "外部サービスへの送信、iCloud同期、保存期間などの詳細を記載しています。",
    "Details on external service transmissions, iCloud sync, and data retention.",
    "Chi tiết về gửi dữ liệu đến dịch vụ bên ngoài, đồng bộ iCloud và thời gian lưu giữ.",
  );
  String get applePolicy => _t(
    "Apple プライバシーポリシー",
    "Apple Privacy Policy",
    "Chính sách quyền riêng tư Apple",
  );
  String get appleMediaTerms => _t(
    "Apple メディアサービス利用規約",
    "Apple Media Services Terms",
    "Điều khoản Dịch vụ Media của Apple",
  );
  String get googlePolicy => _t(
    "Google プライバシーポリシー",
    "Google Privacy Policy",
    "Chính sách quyền riêng tư Google",
  );
  String get relatedPolicies =>
      _t("関連ポリシー", "Related Policies", "Chính sách liên quan");
  String get relatedPoliciesFooter => _t(
    "iTunes Search APIおよびApple配信メディアにはAppleの規約が、Google AI検索機能にはGoogleのポリシーが適用されます。",
    "Apple's terms apply to the iTunes Search API and Apple-hosted media; Google's policy applies to the Google AI search feature.",
    "Điều khoản của Apple áp dụng cho iTunes Search API và media qua Apple; chính sách của Google áp dụng cho tính năng tìm kiếm AI của Google.",
  );
}
