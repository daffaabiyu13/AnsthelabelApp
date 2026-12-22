import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/product_detail.dart';
import '../utils/hex_color.dart';

enum CameraAccess { granted, denied, blocked }

enum TryOnError { camera, engine }

/// Puts a hijab on the customer's face with the front camera and the DeepAR
/// SDK. TryOnPlugin.kt is the Android side.
///
/// Each hijab has an effect file made in DeepAR Studio, named after the product
/// id: `assets/effects/hijab_01.deepar`, with the cloth in a node `Hijab_01`.
class TryOnService {
  static const _channel = MethodChannel('ansthelabel/try_on');

  const TryOnService();

  static String _number(int productId) => productId.toString().padLeft(2, '0');

  static String _effect(int productId) =>
      'assets/effects/hijab_${_number(productId)}.deepar';

  /// Colours that can be tried on: the catalogue has to know how they look.
  static List<ProductColor> colorsOf(ProductDetail product) => product.colors
      .where((c) => parseHexColor(c.hex) != null)
      .toList(growable: false);

  /// Whether [product] has an effect file and this build has a DeepAR licence
  /// key.
  Future<bool> isAvailable(ProductDetail product) async {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) return false;
    if (colorsOf(product).isEmpty) return false;
    final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (!assets.listAssets().contains(_effect(product.id))) return false;
    final hasKey = await _channel.invokeMethod<bool>('hasLicenseKey') ?? false;
    if (!hasKey && kDebugMode) {
      debugPrint('Tombol "Coba Warna" disembunyikan karena kunci DeepAR belum '
          'diisi di android/deepar.properties. Lihat README.md.');
    }
    return hasKey;
  }

  /// Asks for the camera, unless the customer already allowed it.
  Future<CameraAccess> requestCamera() async {
    final answer = await _channel.invokeMethod<String>('requestCamera');
    return CameraAccess.values.byName(answer ?? CameraAccess.denied.name);
  }

  Future<bool> hasCamera() async =>
      await _channel.invokeMethod<bool>('hasCamera') ?? false;

  Future<void> openSettings() => _channel.invokeMethod('openSettings');

  /// Starts the camera and returns the id of the texture it is shown in, which
  /// stays empty until [onReady]. [size] is in physical pixels.
  Future<int> start({
    required ProductDetail product,
    required ProductColor color,
    required Size size,
    required VoidCallback onReady,
    required ValueChanged<bool> onFaceVisible,
    required ValueChanged<TryOnError> onError,
  }) async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'ready':
          onReady();
        case 'face':
          onFaceVisible(call.arguments as bool);
        case 'error':
          onError(TryOnError.values.byName(call.arguments as String));
      }
    });
    final texture = await _channel.invokeMethod<int>('start', {
      'effect': _effect(product.id),
      'node': 'Hijab_${_number(product.id)}',
      'color': _rgb(color),
      ..._pixels(size),
    });
    return texture!;
  }

  Future<void> resize(Size size) =>
      _channel.invokeMethod('resize', _pixels(size));

  Future<void> setColor(ProductColor color) =>
      _channel.invokeMethod('setColor', _rgb(color));

  Future<void> stop() {
    _channel.setMethodCallHandler(null);
    return _channel.invokeMethod('stop');
  }

  static Map<String, int> _pixels(Size size) => {
        'width': size.width.round(),
        'height': size.height.round(),
      };

  /// The folds are drawn by darkening the colour, so pure black would lose
  /// them. Anything darker than this shows as a very dark grey instead.
  static const _darkest = 0x1C / 0xFF;

  static List<double> _rgb(ProductColor color) {
    final c = parseHexColor(color.hex)!;
    final tooDark = c.r < _darkest && c.g < _darkest && c.b < _darkest;
    return tooDark ? [_darkest, _darkest, _darkest] : [c.r, c.g, c.b];
  }
}
