import 'package:intl/intl.dart';

import 'app_language.dart';

part 'app_strings.g.dart';

/// 文言。正は Swift 版 `LocalizedStrings` と `PrivacyText`。
/// `t(ja, en, vi)` だけの項目は `tool/import_strings.py` が `app_strings.g.dart` に写す。
/// 中に処理がある項目だけ、ここに手で写す。
abstract class _StringsBase {
  const _StringsBase(this.language);

  final AppLanguage language;

  String _t(String ja, String en, String vi) => switch (language) {
    AppLanguage.japanese => ja,
    AppLanguage.english => en,
    AppLanguage.vietnamese => vi,
  };
}

class AppStrings extends _StringsBase with _GeneratedStrings {
  const AppStrings(super.language);

  /// プライバシー画面などの文言（Swift: `PrivacyText`）。
  PrivacyStrings get privacy => PrivacyStrings(language);

  // ---- Flutter 版で足した文言（Swift 版に無い） ----

  /// シェイクの巻き戻しのオン・オフ（Swift 版はオフにできない）。
  String get shakeRewindToggle =>
      _t('端末を振って巻き戻す', 'Shake to Rewind', 'Lắc để tua lại');
  String get shakeRewindOff => _t('オフ', 'Off', 'Tắt');
  // 設定の並び（2026-12-26 利用者の指示。「再生とデータ」→「データ管理」→「データの管理」が深いので、
  // 「再生」と「データ」に分け、間のページをなくした）。
  String get settingsPlayback => _t('再生', 'Playback', 'Phát');
  String get settingsDataSection => _t('データ', 'Data', 'Dữ liệu');
  String get backupAndDelete =>
      _t('バックアップと削除', 'Backup and Delete', 'Sao lưu và xóa');
  String get backupAndDeleteFooter => _t(
    'JSON の書き出し・読み込み、フォルダの一括削除、購入状態に戻すができます。',
    'Export and import JSON, delete folders in bulk, or reset to factory.',
    'Xuất và nhập JSON, xóa thư mục hàng loạt hoặc đặt lại về ban đầu.',
  );
  String get allFolders => _t('すべてのフォルダ', 'All Folders', 'Tất cả thư mục');
  String get allShows => _t('すべての番組', 'All Shows', 'Tất cả chương trình');
  String selectedCount(int n) => _t('$n件', '$n selected', 'Đã chọn $n');
  String get backupSelectionFooter => _t(
    '下の一覧で選んだフォルダと番組が対象です。フォルダを消すと、中のフォルダも消えます（番組とエピソードは残ります）。',
    'Applies to the folders and shows you select below. Deleting a folder also deletes the folders inside it (shows and episodes are kept).',
    'Áp dụng cho thư mục và chương trình bạn chọn bên dưới. Xóa thư mục cũng xóa các thư mục bên trong (chương trình và tập vẫn được giữ).',
  );
  String get resetFooter => _t(
    '購入状態に戻すと、端末のデータを消去します。iCloud の同期データも消すかは、上のスイッチで選べます。',
    'Reset to Factory erases the data on this device. Use the switch above to also delete iCloud sync data.',
    'Đặt lại về ban đầu sẽ xóa dữ liệu trên thiết bị. Dùng công tắc ở trên để xóa cả dữ liệu đồng bộ iCloud.',
  );

  /// 「非表示」の注記の続き（同じ行に続けるので、英語とベトナム語は前に空白）。
  String get hidePlayedKeepsFavorites => _t(
    'お気に入りにしたエピソードは、再生済みでも隠しません。',
    ' Favorited episodes stay visible even after you play them.',
    ' Các tập yêu thích vẫn hiển thị kể cả khi đã nghe.',
  );

  /// 再生を始めた直後は振っても戻さない、という注記。
  String get shakeRewindGraceNote => _t(
    '再生を始めてから5秒間は、端末を振っても戻りません。',
    'Shaking does nothing for 5 seconds after playback starts.',
    'Trong 5 giây sau khi bắt đầu phát, lắc máy sẽ không tua lại.',
  );

  /// データベースを開けなかったとき（Swift 版はストアを消して作り直すので、この案内が無い）。
  String get libraryOpenFailedTitle => _t(
    'ライブラリを開けませんでした',
    'Couldn’t open your library',
    'Không mở được thư viện',
  );
  String get libraryOpenFailedBody => _t(
    'データは消していません。アプリを終了して開き直してください。続く場合は、端末の空き容量を確認してください。',
    'Your data has not been deleted. Quit and reopen the app. If this keeps happening, check your device’s free storage.',
    'Dữ liệu chưa bị xóa. Hãy thoát và mở lại ứng dụng. Nếu vẫn lỗi, hãy kiểm tra dung lượng trống của thiết bị.',
  );

  /// 長い一覧の下のジャンプで、今のエピソードの行へ。
  String get jumpToNowPlayingEpisode =>
      _t('再生中のエピソードへ', 'Jump to the current episode', 'Đến tập đang phát');

  /// 再生ボタンの読み上げ（Swift 版はアイコンだけで文言が無い）。
  String get playerPlay => _t('再生', 'Play', 'Phát');
  String get playerPause => _t('一時停止', 'Pause', 'Tạm dừng');
  String get playerSkipBack15 => _t('15秒戻る', 'Back 15 seconds', 'Lùi 15 giây');
  String get playerSkipForward15 =>
      _t('15秒進む', 'Forward 15 seconds', 'Tiến 15 giây');
  String get playerPosition => _t('再生位置', 'Playback position', 'Vị trí phát');

  /// 再生画面の概要の見出し。
  String get playerSummary => _t('概要', 'Description', 'Mô tả');

  /// 再生できなかったとき。
  String get playerCannotPlay => _t(
    'このエピソードを再生できませんでした',
    'Couldn’t play this episode',
    'Không phát được tập này',
  );

  // ---- 以下、手で写した項目（Swift の同名メンバーを正とする） ----

  // 番組追加（ステップ11。Swift 版に無い、短い動線のための文言）。
  String addShowAdded(String title, String? folder) => folder == null
      ? _t('「$title」を追加しました', 'Added “$title”', 'Đã thêm “$title”')
      : _t(
          '「$title」を「$folder」に追加しました',
          'Added “$title” to “$folder”',
          'Đã thêm “$title” vào “$folder”',
        );
  String addShowAddedCount(int n, String? folder) => folder == null
      ? _t('$n件の番組を追加しました', 'Added $n shows', 'Đã thêm $n chương trình')
      : _t(
          '$n件の番組を「$folder」に追加しました',
          'Added $n shows to “$folder”',
          'Đã thêm $n chương trình vào “$folder”',
        );
  String addShowQuickAdd(String title) =>
      _t('「$title」を追加', 'Add “$title”', 'Thêm “$title”');
  String get addShowNewFolder => _t('新しいフォルダ', 'New Folder', 'Thư mục mới');
  String get addShowToThisFolder => _t(
    'このフォルダに番組を追加',
    'Add Shows to This Folder',
    'Thêm chương trình vào thư mục này',
  );
  String get openPrivacySettings =>
      _t('プライバシーを開く', 'Open Privacy', 'Mở Quyền riêng tư');

  // ---- ステップ12で足したもの（Swift 版は OS の部品が出していた文言）
  String get back => _t('戻る', 'Back', 'Quay lại');
  String get decrease => _t('減らす', 'Decrease', 'Giảm');
  String get increase => _t('増やす', 'Increase', 'Tăng');
  String get selected => _t('選択中', 'Selected', 'Đã chọn');
  String libraryImportDone(int folders, int shows) => _t(
    '取り込みました（フォルダ $folders 件、番組 $shows 件）。',
    'Imported ($folders folders, $shows shows).',
    'Đã nhập ($folders thư mục, $shows chương trình).',
  );
  String get libraryImportInvalidFile => _t(
    'osmPod の書き出しファイルとして読めませんでした。',
    'This file could not be read as an osmPod export.',
    'Không đọc được tệp này như tệp xuất osmPod.',
  );
  // Swift はこの1行だけ PrivacyText に直書きしていた。
  String get resetAlsoDeletesCloudData => _t(
    'Factory Reset時にiCloud同期データも削除',
    'Also delete iCloud sync data on Factory Reset',
    'Cũng xóa dữ liệu đồng bộ iCloud khi Factory Reset',
  );

  /// Swift `SyncError.dataTooLarge`（Swift は日本語だけ）。
  String cloudSyncTooLarge(int bytes) {
    final mb = (bytes / 1000000).toStringAsFixed(1);
    return _t(
      'ライブラリデータ ($mb MB) が iCloud 同期の上限 (1 MB) を超えています。',
      'The library data ($mb MB) exceeds the iCloud sync limit (1 MB).',
      'Dữ liệu thư viện ($mb MB) vượt quá giới hạn đồng bộ iCloud (1 MB).',
    );
  }

  String get downloadFailed => _t(
    'ダウンロードできませんでした。通信を確かめて、もう一度お試しください。',
    'The download failed. Check your connection and try again.',
    'Không tải được. Hãy kiểm tra kết nối rồi thử lại.',
  );
  String get downloading => _t('ダウンロード中', 'Downloading', 'Đang tải');

  String resolvedEpisodeTitle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == 'Untitled Episode') {
      return untitledEpisode;
    }
    return trimmed;
  }

  /// Swift は `DateFormatter` の `.medium`（言語のロケール）。日本語の iOS の medium は `y/MM/dd`。
  String showManagementRegisteredAt(DateTime date) {
    final formatted = language == AppLanguage.japanese
        ? DateFormat('y/MM/dd', language.localeTag).format(date.toLocal())
        : DateFormat.yMMMd(language.localeTag).format(date.toLocal());
    return _t('登録: $formatted', 'Added: $formatted', 'Đăng ký: $formatted');
  }

  /// iCloud の最終同期の日時。Swift は「◯分前」の相対表示だが、ここは日時を出す。
  String cloudSyncDate(DateTime date) => language == AppLanguage.japanese
      ? DateFormat('y/MM/dd HH:mm', language.localeTag).format(date.toLocal())
      : DateFormat.yMMMd(language.localeTag).add_Hm().format(date.toLocal());

  String localFilesImportedCount(int imported, {required int failed}) {
    if (failed == 0) {
      return _t(
        '$imported件を読み込みました',
        '$imported file(s) imported',
        'Đã nhập $imported tệp',
      );
    }
    return _t(
      '$imported件を読み込みました（$failed件失敗）',
      '$imported imported, $failed failed',
      'Đã nhập $imported tệp ($failed thất bại)',
    );
  }

  String discoverRSSFetchConfirmMessage({required List<String> urls}) {
    final destinations = urls.take(8).join('\n');
    final remainder = urls.length > 8 ? urls.length - 8 : 0;
    final suffix = remainder > 0
        ? _t(
            '\nほか $remainder 件',
            '\nand $remainder more',
            '\nvà $remainder URL khác',
          )
        : '';
    return _t(
      '次のURLへ直接接続し、番組名・画像URLなどのRSS情報を取得します。接続先にはIPアドレス等が伝わる場合があります。よろしいですか？\n\n$destinations$suffix',
      'osmPod will connect directly to these URLs and fetch RSS data such as show titles and artwork URLs. The destinations may receive data such as your IP address. Continue?\n\n$destinations$suffix',
      'osmPod sẽ kết nối trực tiếp đến các URL sau và tải dữ liệu RSS như tên chương trình và URL ảnh. Máy chủ đích có thể nhận dữ liệu như địa chỉ IP. Tiếp tục?\n\n$destinations$suffix',
    );
  }

  String discoverWithAIQuery({required String topic}) {
    if (topic.isEmpty) {
      return _t(
        'おすすめのポッドキャスト番組とそれぞれのRSSフィードURL（https://で始まるURL）を3件教えてください',
        'Please list 3 recommended podcasts with their RSS feed URLs (starting with https://)',
        'Vui lòng liệt kê 3 podcast được đề xuất kèm URL RSS (bắt đầu bằng https://)',
      );
    }
    return _t(
      '「$topic」を聴けるポッドキャスト番組とそれぞれのRSSフィードURL（https://で始まるURL）を3件教えてください',
      'Please list 3 podcasts about "$topic" with their RSS feed URLs (starting with https://)',
      'Vui lòng liệt kê 3 podcast về "$topic" kèm URL RSS (bắt đầu bằng https://)',
    );
  }

  String sendToGoogleConfirmMessage({required String topic}) {
    if (topic.isEmpty) {
      return _t(
        'Safariを開き、Google LLCのGoogle検索（AIモード）へ「おすすめ番組とRSS URLを3件」という定型文を送信します。入力した話題は送信されませんが、Google側でIPアドレス、端末・ブラウザ情報、Cookieやアカウント情報等が処理され、検索履歴に保存される場合があります。目的は番組候補の提案です。続けますか？',
        'Safari will send a fixed request—“3 recommended podcasts and RSS URLs”—to Google Search (AI Mode), operated by Google LLC. No topic you typed is sent, but Google may process your IP address, device/browser data, cookies or account data, and may retain the query in search history. The purpose is to suggest podcasts. Continue?',
        'Safari sẽ gửi yêu cầu cố định “3 podcast đề xuất và URL RSS” đến Google Search (Chế độ AI) của Google LLC. Không có chủ đề bạn nhập được gửi, nhưng Google có thể xử lý địa chỉ IP, dữ liệu thiết bị/trình duyệt, cookie hoặc tài khoản và có thể lưu truy vấn vào lịch sử tìm kiếm. Mục đích là gợi ý podcast. Tiếp tục?',
      );
    }
    return _t(
      'Safariを開き、Google LLCのGoogle検索（AIモード）へ、あなたが入力した話題「$topic」を含む番組提案依頼を送信します。話題には氏名、健康、趣味などの個人情報・センシティブ情報が含まれる可能性があります。Google側でIPアドレス、端末・ブラウザ情報、Cookieやアカウント情報等が処理され、検索履歴に保存される場合があります。目的は話題に合う番組候補の提案です。続けますか？',
      'Safari will send a podcast recommendation request containing your topic—“$topic”—to Google Search (AI Mode), operated by Google LLC. Your topic may contain personal or sensitive information such as names, health details, or interests. Google may process your IP address, device/browser data, cookies or account data, and may retain the query in search history. The purpose is to suggest podcasts matching your topic. Continue?',
      'Safari sẽ gửi yêu cầu gợi ý podcast có chủ đề bạn nhập—“$topic”—đến Google Search (Chế độ AI) của Google LLC. Chủ đề có thể chứa thông tin cá nhân hoặc nhạy cảm như tên, sức khỏe hoặc sở thích. Google có thể xử lý địa chỉ IP, dữ liệu thiết bị/trình duyệt, cookie hoặc tài khoản và có thể lưu truy vấn vào lịch sử. Mục đích là gợi ý podcast phù hợp. Tiếp tục?',
    );
  }

  /// Swift の複数行文字列（`"""`）。本番の Bundle ID が書かれているが、Swift 版の文言どおりに写す。
  String get purchaseProductNotFound => _t(
    '購入商品が見つかりませんでした。\n'
        'App Store Connect 側で以下を確認してください:\n'
        '1) Product ID が com.osamushikubo.osmPod.upgrade と完全一致\n'
        '2) 本アプリ（Bundle ID: com.osamushikubo.osmPod）に紐づく IAP になっている\n'
        '3) IAP のステータスが取得可能状態（Draft/Missing Metadata ではない）',
    'The purchase product was not found.\n'
        'In App Store Connect, verify:\n'
        '1) Product ID exactly matches com.osamushikubo.osmPod.upgrade\n'
        '2) IAP is linked to this app (Bundle ID: com.osamushikubo.osmPod)\n'
        '3) IAP status is available (not Draft/Missing Metadata)',
    'Không tìm thấy sản phẩm mua.\n'
        'Trong App Store Connect, kiểm tra:\n'
        '1) Product ID khớp com.osamushikubo.osmPod.upgrade\n'
        '2) IAP thuộc app này (Bundle ID: com.osamushikubo.osmPod)\n'
        '3) Trạng thái IAP có thể dùng (không phải Draft/Missing Metadata)',
  );

  // ---- 設定の選択肢の表示名（Swift: `AppSettings.swift` の各 enum の displayName） ----

  /// `AutoPlayOrder.displayName`。
  String autoPlayOrderName(String rawValue) => switch (rawValue) {
    'oldest' => _t('古いエピソードから', 'Oldest first', 'Cũ nhất trước'),
    'random' => _t('ランダム', 'Random', 'Ngẫu nhiên'),
    _ => _t('新しいエピソードから', 'Newest first', 'Mới nhất trước'),
  };

  /// `HapticIntensity.displayName`。
  String hapticIntensityName(String rawValue) => switch (rawValue) {
    'light' => _t('弱', 'Light', 'Nhẹ'),
    'strong' => _t('強', 'Strong', 'Mạnh'),
    _ => _t('中', 'Medium', 'Trung bình'),
  };
}

class PrivacyStrings extends _StringsBase
    with _GeneratedPrivacyText, _GeneratedPrivacyViewText {
  const PrivacyStrings(super.language);
}
