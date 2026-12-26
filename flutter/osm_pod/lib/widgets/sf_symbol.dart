import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum SfWeight { regular, medium, semibold, bold }

enum SfScale { small, medium, large }

/// Swift 版と同じ SF Symbols を、端末の OS に描いてもらって表示する。
/// Flutter のアイコンフォントには、Swift 版で使っている記号が無いため。
class SfSymbol extends StatefulWidget {
  const SfSymbol(
    this.name, {
    super.key,
    required this.size,
    required this.color,
    this.weight = SfWeight.regular,
    this.scale = SfScale.medium,
  });

  final String name;
  final double size;
  final Color color;
  final SfWeight weight;
  final SfScale scale;

  /// 最初の表示で記号が遅れて出ないように、先に読み込む。
  static Future<void> preload(Iterable<SfSymbol> symbols) => Future.wait(
    symbols.map((s) => _SymbolCache.load(s._key(_platformPixelRatio))),
  );

  static double get _platformPixelRatio =>
      WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio;

  _SymbolKey _key(double pixelRatio) => (
    name: name,
    size: size,
    weight: weight,
    scale: scale,
    pixelRatio: pixelRatio,
  );

  @override
  State<SfSymbol> createState() => _SfSymbolState();
}

class _SfSymbolState extends State<SfSymbol> {
  _SymbolKey? _key;
  ui.Image? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(SfSymbol oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve();
  }

  void _resolve() {
    final key = widget._key(MediaQuery.devicePixelRatioOf(context));
    if (key == _key) return;
    _key = key;
    _image = _SymbolCache.images[key];
    if (_image != null) return;
    _SymbolCache.load(key).then((image) {
      if (mounted && key == _key && image != null) {
        setState(() => _image = image);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return SizedBox.square(dimension: widget.size);
    return RawImage(
      image: image,
      scale: _key!.pixelRatio,
      color: widget.color,
      colorBlendMode: BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
    );
  }
}

typedef _SymbolKey = ({
  String name,
  double size,
  SfWeight weight,
  SfScale scale,
  double pixelRatio,
});

abstract final class _SymbolCache {
  static const _channel = MethodChannel('osm_pod/sf_symbol');
  static final images = <_SymbolKey, ui.Image>{};
  static final _loading = <_SymbolKey, Future<ui.Image?>>{};

  static Future<ui.Image?> load(_SymbolKey key) =>
      _loading.putIfAbsent(key, () => _render(key));

  /// 記号が無い名前や、iOS 以外（単体テストなど）では null。
  static Future<ui.Image?> _render(_SymbolKey key) async {
    final Uint8List? png;
    try {
      png = await _channel.invokeMethod<Uint8List>('render', {
        'name': key.name,
        'size': key.size,
        'weight': key.weight.name,
        'scale': key.scale.name,
        'pixelRatio': key.pixelRatio,
      });
    } on MissingPluginException {
      return null;
    }
    if (png == null) return null;
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return images[key] = image;
  }
}
