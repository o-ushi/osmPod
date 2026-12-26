import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../theme/app_palette.dart';
import 'sf_symbol.dart';

/// アートワークの読み込みとキャッシュ（Swift `ThumbnailImageCache`）。一覧のサムネイルと
/// 再生画面が同じこれを使う。メモリ（件数と総量に上限）と、端末の Caches フォルダに持つ。
class ArtworkCache {
  ArtworkCache._();

  static final instance = ArtworkCache._();

  static const _memoryCountLimit = 200;
  static const _memoryByteLimit = 40 * 1024 * 1024;

  final _memory = <String, Uint8List>{}; // 入れた順を保つ（古いものから捨てる）
  var _memoryBytes = 0;
  final _inFlight = <String, Future<Uint8List?>>{};
  Directory? _dir;
  http.Client _client = http.Client();

  /// テスト用。
  @visibleForTesting
  set client(http.Client c) => _client = c;

  /// http は https に直して読む（Swift と同じ）。空や読めない URL は null。
  static Uri? resolve(String? raw) {
    final t = raw?.trim();
    if (t == null || t.isEmpty) return null;
    final uri = Uri.tryParse(t);
    if (uri == null || !uri.hasScheme) return null;
    if (uri.scheme.toLowerCase() == 'http') return uri.replace(scheme: 'https');
    if (uri.scheme.toLowerCase() != 'https') return null;
    return uri;
  }

  Uint8List? memoryHit(Uri url) {
    final key = url.toString();
    final hit = _memory.remove(key);
    if (hit != null) _memory[key] = hit; // 最近使ったものを後ろへ
    return hit;
  }

  Future<Uint8List?> data(Uri url) {
    final key = url.toString();
    if (memoryHit(url) case final hit?) return Future.value(hit);
    // 片付けは値を返さない形で書く。`() => _inFlight.remove(key)` だと取り除いた
    // Future 自身を返し、whenComplete がそれを待って永久に終わらない。
    return _inFlight[key] ??= _load(key, url).whenComplete(() {
      _inFlight.remove(key);
    });
  }

  Future<Uint8List?> _load(String key, Uri url) async {
    final file = await _file(key);
    try {
      if (file != null && await file.exists()) {
        final bytes = await file.readAsBytes();
        _remember(key, bytes);
        return bytes;
      }
    } on FileSystemException {
      // 読めなければ取り直す。
    }
    try {
      final response = await _client.get(url);
      if (response.statusCode < 200 || response.statusCode > 299) return null;
      final bytes = response.bodyBytes;
      if (bytes.isEmpty) return null;
      _remember(key, bytes);
      try {
        await file?.writeAsBytes(bytes, flush: false);
      } on FileSystemException {
        // 保存できなくても表示はする。
      }
      return bytes;
    } on Object {
      return null;
    }
  }

  void _remember(String key, Uint8List bytes) {
    _memory.remove(key);
    _memory[key] = bytes;
    _memoryBytes += bytes.length;
    while (_memory.length > _memoryCountLimit ||
        _memoryBytes > _memoryByteLimit) {
      final oldest = _memory.keys.first;
      _memoryBytes -= _memory.remove(oldest)!.length;
    }
  }

  Future<File?> _file(String key) async {
    try {
      _dir ??= await Directory(
        p.join((await getApplicationCacheDirectory()).path, 'osmPodArtwork'),
      ).create(recursive: true);
    } on Object {
      return null;
    }
    return File(p.join(_dir!.path, _fnv1a64(key)));
  }

  /// ファイル名用の安定した短いハッシュ（起動をまたいで同じ値になる）。
  static String _fnv1a64(String s) {
    var hash = BigInt.parse('cbf29ce484222325', radix: 16);
    final prime = BigInt.parse('100000001b3', radix: 16);
    final mask = (BigInt.one << 64) - BigInt.one;
    for (final b in utf8.encode(s)) {
      hash = ((hash ^ BigInt.from(b)) * prime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  /// 購入時の状態へ戻すとき。メモリもディスクも消す。
  Future<void> deleteAll() async {
    purgeMemory();
    try {
      final dir = Directory(
        p.join((await getApplicationCacheDirectory()).path, 'osmPodArtwork'),
      );
      if (await dir.exists()) await dir.delete(recursive: true);
    } on Object {
      // 消せなくても続ける（次に読むとき取り直す）。
    }
    _dir = null;
  }

  /// 低メモリのとき。ディスクは残す。
  void purgeMemory() {
    _memory.clear();
    _memoryBytes = 0;
  }
}

/// 角丸の正方形のアートワーク。無い・読めないときは記号を出す。表示の大きさだけ引数で変える
/// （画像は表示の大きさに縮めて解く）。
class ArtworkImage extends StatefulWidget {
  const ArtworkImage({
    super.key,
    required this.url,
    required this.placeholderSymbol,
    this.size = 44,
    this.cornerRadius = 10,
  });

  final String? url;
  final String placeholderSymbol;
  final double size;
  final double cornerRadius;

  @override
  State<ArtworkImage> createState() => _ArtworkImageState();
}

class _ArtworkImageState extends State<ArtworkImage> {
  Uint8List? _bytes;
  Uri? _loading;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ArtworkImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _start();
  }

  void _start() {
    final url = ArtworkCache.resolve(widget.url);
    _loading = url;
    if (url == null) {
      _bytes = null;
      return;
    }
    _bytes = ArtworkCache.instance.memoryHit(url);
    if (_bytes != null) return;
    ArtworkCache.instance.data(url).then((bytes) {
      if (!mounted || _loading != url) return;
      setState(() => _bytes = bytes);
    });
  }

  @override
  Widget build(BuildContext context) {
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(widget.cornerRadius),
    );
    final bytes = _bytes;
    final px = (widget.size * MediaQuery.devicePixelRatioOf(context)).round();
    return Container(
      width: widget.size,
      height: widget.size,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: AppPalette.selectedSurface,
        shape: shape,
      ),
      alignment: Alignment.center,
      child: bytes == null
          ? SfSymbol(
              widget.placeholderSymbol,
              size: widget.size * 0.42,
              color: AppPalette.accent.withValues(alpha: 0.7),
            )
          : Image(
              image: ResizeImage(
                MemoryImage(bytes),
                width: px,
                height: px,
                policy: ResizeImagePolicy.fit,
              ),
              width: widget.size,
              height: widget.size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => SfSymbol(
                widget.placeholderSymbol,
                size: widget.size * 0.42,
                color: AppPalette.accent.withValues(alpha: 0.7),
              ),
            ),
    );
  }
}
