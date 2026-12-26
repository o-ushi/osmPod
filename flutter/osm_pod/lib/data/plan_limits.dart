import '../l10n/app_strings.dart';

/// FREE の件数上限。正は Swift 版 `PlanStore`（番組 3 件・フォルダ 5 件）。
/// 上限の判定はすべてここを通す。件数は「いまの件数」で数え、既定フォルダ3件も入る。
abstract final class PlanLimits {
  static const freeShowLimit = 3;
  static const freeFolderLimit = 5;

  /// 有料版の商品 ID。
  static const productID = 'com.osamushikubo.osmPod.upgrade';

  static bool canRegisterAnotherShow({
    required bool isPaid,
    required int showCount,
  }) => isPaid || showCount < freeShowLimit;

  static bool canCreateAnotherFolder({
    required bool isPaid,
    required int folderCount,
  }) => isPaid || folderCount < freeFolderLimit;
}

enum PlanLimitKind { showRegistration, folderCreation }

/// FREE の上限に達した。画面はこれを受けて案内を出す（文言は
/// `showRegistrationLimitReached` / `folderCreationLimitReached`）。
class PlanLimitExceeded implements Exception {
  const PlanLimitExceeded(this.kind);

  final PlanLimitKind kind;

  /// 画面に出す理由（Swift `PlanLimitExceededError.errorDescription`）。
  String message(AppStrings s) => switch (kind) {
    PlanLimitKind.showRegistration => s.showRegistrationLimitReached,
    PlanLimitKind.folderCreation => s.folderCreationLimitReached,
  };

  @override
  String toString() => 'PlanLimitExceeded(${kind.name})';
}
