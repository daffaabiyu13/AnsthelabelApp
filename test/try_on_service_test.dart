import 'dart:convert';
import 'dart:io';

import 'package:ansthelabel/models/product_detail.dart';
import 'package:ansthelabel/services/try_on_service.dart';
import 'package:ansthelabel/utils/hex_color.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_try_on.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const service = TryOnService();
  late FakeTryOn android;

  setUp(() => android = FakeTryOn(binding.defaultBinaryMessenger));

  Future<List<double>> startedColor(ProductColor color) async {
    await service.start(
      product: product(),
      color: color,
      size: const Size(1080, 1500.4),
      onReady: () {},
      onFaceVisible: (_) {},
      onError: (_) {},
    );
    return (android.last('start').arguments['color'] as List).cast<double>();
  }

  test('reads catalogue colour codes', () {
    expect(parseHexColor('#BDB76B'), const Color(0xFFBDB76B));
    expect(parseHexColor('bdb76b'), const Color(0xFFBDB76B));
    expect(parseHexColor('#80BDB76B'), const Color(0x80BDB76B));
    for (final bad in [null, '', '#FFF', 'khaki!', '#GGGGGG']) {
      expect(parseHexColor(bad), isNull, reason: '$bad');
    }
  });

  test('every hijab of the catalogue can be tried on, clothes cannot',
      () async {
    final catalogue =
        jsonDecode(File('ar_assets/katalog/manifest.json').readAsStringSync());
    for (final p in catalogue['produk'] as List) {
      expect(
        await service.isAvailable(product(id: p['produk_id'] as int)),
        p['jenis'] == 'hijab',
        reason: p['nama'] as String,
      );
    }
  });

  test('is not offered without a licence key or a known colour', () async {
    expect(await service.isAvailable(product(colors: [noHex])), isFalse);
    android.licenseKey = false;
    expect(await service.isAvailable(product()), isFalse);
  });

  test('tells Android which effect, node, size and colour to use', () async {
    final color = await startedColor(khaki);
    expect(android.last('start').arguments, {
      'effect': 'assets/effects/hijab_01.deepar',
      'node': 'Hijab_01',
      'width': 1080,
      'height': 1500,
      'color': color,
    });
    expect(color[0], closeTo(0xBD / 255, 1e-6));
    expect(color[1], closeTo(0xB7 / 255, 1e-6));
    expect(color[2], closeTo(0x6B / 255, 1e-6));
  });

  test('keeps the folds visible in black', () async {
    expect(await startedColor(black), everyElement(closeTo(0x1C / 255, 1e-6)));
  });
}
