import 'package:ansthelabel/models/product_detail.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for TryOnPlugin.kt and records what the app asks of it.
class FakeTryOn {
  static const _channel = MethodChannel('ansthelabel/try_on');

  final TestDefaultBinaryMessenger _messenger;
  final List<MethodCall> calls = [];

  bool licenseKey = true;
  bool camera = true;
  String cameraAnswer = 'granted';

  FakeTryOn(this._messenger) {
    _messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'hasLicenseKey' => licenseKey,
        'hasCamera' => camera,
        'requestCamera' => cameraAnswer,
        'start' => 7,
        _ => null,
      };
    });
  }

  Iterable<String> get methods => calls.map((c) => c.method);

  MethodCall last(String method) => calls.lastWhere((c) => c.method == method);

  /// An event from the Android side.
  Future<void> send(String event, [Object? argument]) =>
      _messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(MethodCall(event, argument)),
        (_) {},
      );
}

const khaki = ProductColor(id: 8, name: 'Khaki', hex: '#BDB76B');
const black = ProductColor(id: 1, name: 'Hitam', hex: '#000000');
const noHex = ProductColor(id: 99, name: 'Tanpa kode');

ProductDetail product({int id = 1, List<ProductColor>? colors}) =>
    ProductDetail(
      id: id,
      name: 'Scarf Hijab Polos',
      price: 50000,
      stock: 4,
      colors: colors ?? const [khaki, black, noHex],
    );
