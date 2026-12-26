/// 日付の表示形式（設定 `dateFormat`）。正は Swift 版 `DateFormat`。保存値は rawValue。
enum DateFormatSetting {
  yyyyMMdd('yyyy/MM/dd'),
  ddMMyyyy('dd/MM/yyyy');

  const DateFormatSetting(this.rawValue);

  final String rawValue;

  static const defaultValue = DateFormatSetting.yyyyMMdd;

  static DateFormatSetting fromRaw(String? raw) => values.firstWhere(
    (format) => format.rawValue == raw,
    orElse: () => defaultValue,
  );
}

/// 一覧の日付。正は Swift 版 `Date.compactDisplayString(format:)`（端末の暦の年月日）。
String compactDisplayString(DateTime date, DateFormatSetting format) {
  final local = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final year = local.year.toString().padLeft(4, '0');
  return switch (format) {
    DateFormatSetting.yyyyMMdd => '$year/${two(local.month)}/${two(local.day)}',
    DateFormatSetting.ddMMyyyy => '${two(local.day)}/${two(local.month)}/$year',
  };
}
