/// フィードの概要（HTML のことが多い）を、画面に出す素の文に直す。
String plainTextFromHtml(String raw) {
  var s = raw
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      // 段落は空行で区切り、項目は改行で区切る。
      .replaceAll(
        RegExp(r'</\s*(p|div|h[1-6])\s*>', caseSensitive: false),
        '\n\n',
      )
      .replaceAll(RegExp(r'</\s*li\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '');
  s = s.replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (m) {
    final name = m.group(1)!;
    if (name.startsWith('#')) {
      final hex = name.startsWith('#x') || name.startsWith('#X');
      final code = int.tryParse(
        name.substring(hex ? 2 : 1),
        radix: hex ? 16 : 10,
      );
      return code == null ? m.group(0)! : String.fromCharCode(code);
    }
    return switch (name) {
      'amp' => '&',
      'lt' => '<',
      'gt' => '>',
      'quot' => '"',
      'apos' => "'",
      'nbsp' => ' ',
      _ => m.group(0)!,
    };
  });
  return s
      .split('\n')
      .map((line) => line.trim())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
