import 'dart:convert';

import 'package:ansthelabel/models/product_detail.dart';
import 'package:ansthelabel/providers/cart_provider.dart';
import 'package:ansthelabel/screens/product_detail_screen.dart';
import 'package:ansthelabel/screens/try_on_screen.dart';
import 'package:ansthelabel/services/api_client.dart';
import 'package:ansthelabel/widgets/color_swatch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'fake_try_on.dart';

void main() {
  late FakeTryOn android;
  ProductColor? picked;

  Future<void> openScreen(WidgetTester tester, {String? camera}) async {
    android = FakeTryOn(tester.binding.defaultBinaryMessenger);
    if (camera != null) android.cameraAnswer = camera;
    picked = null;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await Navigator.push(
            context,
            MaterialPageRoute<ProductColor>(
              builder: (_) =>
                  TryOnScreen(product: product(), initialColor: khaki),
            ),
          ),
          child: const Text('buka'),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
  }

  double hintOpacity(WidgetTester tester, String text) => tester
      .widget<AnimatedOpacity>(find.ancestor(
        of: find.text(text),
        matching: find.byType(AnimatedOpacity),
      ))
      .opacity;
  const faceHint = 'Arahkan wajah ke kamera';
  const hairTip = 'Ikat rambut panjang supaya hijab terlihat rapi';

  testWidgets('shows the camera, changes colour and returns the choice',
      (tester) async {
    await openScreen(tester);
    expect(find.text('Menyiapkan kamera...'), findsOneWidget);
    final size = tester.getSize(find.byType(Texture)) * 3;
    final started = android.last('start').arguments as Map;
    expect(started['width'], 1080);
    expect(started['height'], (size.height * 1080 / size.width).round());

    await android.send('ready');
    await tester.pump();
    expect(find.text('Menyiapkan kamera...'), findsNothing);
    expect(hintOpacity(tester, faceHint), 1);

    await android.send('face', true);
    await tester.pump();
    expect(hintOpacity(tester, hairTip), 1);
    await tester.pump(const Duration(seconds: 6));
    expect(hintOpacity(tester, hairTip), 0);

    // From then on only the hint that matters.
    await android.send('face', false);
    await tester.pump();
    expect(hintOpacity(tester, faceHint), 1);
    await android.send('face', true);
    await tester.pump();
    expect(hintOpacity(tester, hairTip), 0);

    // The colour without a code is left out.
    expect(find.byType(ColorSwatchButton), findsNWidgets(2));
    await tester.tap(find.byType(ColorSwatchButton).last);
    await tester.pump();
    expect(find.text('Hitam'), findsOneWidget);
    expect(android.methods, contains('setColor'));

    await tester.tap(find.text('Pilih Warna Ini'));
    await tester.pumpAndSettle();
    expect(picked, black);
    expect(android.methods.last, 'stop');
  });

  testWidgets('asks again after a refusal', (tester) async {
    await openScreen(tester, camera: 'denied');
    expect(android.methods, isNot(contains('start')));
    android.cameraAnswer = 'granted';
    await tester.tap(find.text('Izinkan Kamera'));
    await tester.pump();
    await tester.pump();
    expect(android.methods, contains('start'));
  });

  testWidgets('starts once the camera is allowed in the settings',
      (tester) async {
    await openScreen(tester, camera: 'blocked');
    await tester.tap(find.text('Buka Pengaturan'));
    expect(android.methods, contains('openSettings'));

    Future<void> comeBack() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
    }

    android.camera = false;
    await comeBack();
    expect(android.methods, isNot(contains('start')));
    android.camera = true;
    await comeBack();
    expect(android.methods, contains('start'));
  });

  testWidgets('messages scroll on a small screen with very large text',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openScreen(tester, camera: 'blocked');
    await tester.ensureVisible(find.text('Buka Pengaturan'));
    await tester.tap(find.text('Buka Pengaturan'));
    expect(android.methods, contains('openSettings'));
  });

  testWidgets('offers a retry when the camera fails or nothing happens',
      (tester) async {
    await openScreen(tester);
    await android.send('error', 'camera');
    await tester.pump();
    expect(
        find.textContaining('Kamera depan tidak bisa dibuka'), findsOneWidget);

    await tester.tap(find.text('Coba Lagi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('Coba Warna gagal dibuka.'), findsOneWidget);
    expect(android.methods.where((m) => m == 'start'), hasLength(2));
  });

  testWidgets('product page selects the colour picked in the try-on',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    android = FakeTryOn(tester.binding.defaultBinaryMessenger);
    final client = MockClient((request) async => http.Response(
          jsonEncode({
            'data': {
              'produk_id': 1,
              'nama_produk': 'Scarf Hijab Polos',
              'harga': 50000,
              'stok_produk': 4,
              'warna': [
                {'warna_id': 8, 'nama_warna': 'Khaki', 'kode_hex': '#BDB76B'},
                {'warna_id': 1, 'nama_warna': 'Hitam', 'kode_hex': '#000000'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider(create: (_) => ApiClient(client: client)),
        ChangeNotifierProvider(create: (_) => CartProvider()),
      ],
      child: const MaterialApp(home: ProductDetailScreen(productId: 1)),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();

    expect(find.text('Hitam'), findsNothing);
    await tester.tap(find.text('Coba Warna'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(ColorSwatchButton).last);
    await tester.tap(find.text('Pilih Warna Ini'));
    await tester.pumpAndSettle();
    expect(find.text('Hitam'), findsOneWidget);
  });
}
