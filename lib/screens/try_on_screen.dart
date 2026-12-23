import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product_detail.dart';
import '../services/try_on_service.dart';
import '../theme/app_colors.dart';
import '../widgets/brand_buttons.dart';
import '../widgets/color_swatch.dart';
import '../widgets/loading_placeholders.dart';

enum _Stage { starting, running, denied, blocked, cameraFailed, engineFailed }

/// Front camera with the hijab on the customer's face, to compare its colours.
/// Pops with the colour the customer picked, or null.
class TryOnScreen extends StatefulWidget {
  final ProductDetail product;
  final ProductColor? initialColor;

  const TryOnScreen({super.key, required this.product, this.initialColor});

  @override
  State<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends State<TryOnScreen> with WidgetsBindingObserver {
  static const _service = TryOnService();
  static const _startLimit = Duration(seconds: 20);
  static const _hairTipTime = Duration(seconds: 6);

  /// Drawing sharper than this only costs battery.
  static const _maxTextureWidth = 1080.0;

  late final List<ProductColor> _colors = TryOnService.colorsOf(widget.product);
  late ProductColor _color = _colors.firstWhere(
    (c) => c.id == widget.initialColor?.id,
    orElse: () => _colors.first,
  );

  _Stage _stage = _Stage.starting;
  bool _faceVisible = false;
  bool _hairTipDone = false;
  int? _texture;
  Size _viewSize = Size.zero;
  Timer? _startTimer;
  Timer? _hairTipTimer;
  Animation<double>? _transition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    // Opening the camera would make the page transition stutter.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _transition = ModalRoute.of(context)?.animation;
      if (_transition?.isCompleted ?? true) {
        _open();
      } else {
        _transition!.addStatusListener(_onTransition);
      }
    });
  }

  void _onTransition(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _transition!.removeStatusListener(_onTransition);
    _open();
  }

  @override
  void dispose() {
    _transition?.removeStatusListener(_onTransition);
    _startTimer?.cancel();
    _hairTipTimer?.cancel();
    _service.stop();
    SystemChrome.setPreferredOrientations([]);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The customer may come back from the settings with the camera allowed.
  @override
  Future<void> didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state != AppLifecycleState.resumed || !_waitsForPermission) return;
    final allowed = await _service.hasCamera();
    if (allowed && mounted && _waitsForPermission) _start();
  }

  bool get _waitsForPermission =>
      _stage == _Stage.denied || _stage == _Stage.blocked;

  Future<void> _open() async {
    setState(() => _stage = _Stage.starting);
    final access = await _service.requestCamera();
    if (!mounted) return;
    switch (access) {
      case CameraAccess.granted:
        _start();
      case CameraAccess.denied:
        setState(() => _stage = _Stage.denied);
      case CameraAccess.blocked:
        setState(() => _stage = _Stage.blocked);
    }
  }

  Future<void> _start() async {
    _startTimer?.cancel();
    _startTimer = Timer(_startLimit, () => _fail(TryOnError.engine));
    setState(() {
      _stage = _Stage.starting;
      _faceVisible = false;
    });
    final texture = await _service.start(
      product: widget.product,
      color: _color,
      size: _textureSize(_viewSize),
      onReady: () {
        _startTimer?.cancel();
        setState(() => _stage = _Stage.running);
      },
      onFaceVisible: _onFaceVisible,
      onError: _fail,
    );
    if (mounted) setState(() => _texture = texture);
  }

  void _onFaceVisible(bool visible) {
    setState(() => _faceVisible = visible);
    if (visible) {
      _hairTipTimer ??=
          Timer(_hairTipTime, () => setState(() => _hairTipDone = true));
    }
  }

  void _fail(TryOnError error) {
    _startTimer?.cancel();
    _service.stop();
    setState(() {
      _texture = null;
      _stage = switch (error) {
        TryOnError.camera => _Stage.cameraFailed,
        TryOnError.engine => _Stage.engineFailed,
      };
    });
  }

  void _selectColor(ProductColor color) {
    setState(() => _color = color);
    _service.setColor(color);
  }

  Size _textureSize(Size view) {
    final width = min(
        view.width * MediaQuery.devicePixelRatioOf(context), _maxTextureWidth);
    return view * (width / view.width);
  }

  void _onViewSize(Size size) {
    if (size == _viewSize) return;
    _viewSize = size;
    if (_texture != null) _service.resize(_textureSize(size));
  }

  @override
  Widget build(BuildContext context) {
    final running = _stage == _Stage.running;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: running ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      _onViewSize(constraints.biggest);
                      // Below the loader too: DeepAR stalls when nothing takes
                      // its pictures.
                      return _texture == null
                          ? const SizedBox.shrink()
                          : Texture(textureId: _texture!);
                    },
                  ),
                  if (running)
                    _buildHint()
                  else
                    ColoredBox(
                      color: AppColors.cream,
                      // Scrolls when the text is set very large.
                      child: Center(
                        child: SingleChildScrollView(child: _buildMessage()),
                      ),
                    ),
                  _buildCloseButton(),
                  // Rounded top of the panel below, over the camera picture.
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: AppRadius.lg + 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(AppRadius.lg),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildColors(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage() {
    return switch (_stage) {
      _Stage.starting ||
      _Stage.running =>
        const BrandLoader(label: 'Menyiapkan kamera...'),
      _Stage.denied => EmptyState(
          icon: Icons.photo_camera_outlined,
          title: 'Izin kamera dibutuhkan',
          subtitle: 'Kamera dipakai untuk menampilkan hijab di wajah kamu.',
          action: PrimaryButton(
            label: 'Izinkan Kamera',
            expand: false,
            onPressed: _open,
          ),
        ),
      _Stage.blocked => EmptyState(
          icon: Icons.photo_camera_outlined,
          title: 'Izin kamera dimatikan',
          subtitle: 'Buka Pengaturan, pilih Izin, lalu izinkan Kamera.',
          action: PrimaryButton(
            label: 'Buka Pengaturan',
            expand: false,
            onPressed: _service.openSettings,
          ),
        ),
      _Stage.cameraFailed => ErrorState(
          message: 'Kamera depan tidak bisa dibuka. Tutup aplikasi lain yang '
              'memakai kamera, lalu coba lagi.',
          onRetry: _open,
        ),
      _Stage.engineFailed => ErrorState(
          message: 'Coba Warna gagal dibuka.',
          onRetry: _open,
        ),
    };
  }

  Widget _buildCloseButton() {
    return SafeArea(
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: IconButton.filled(
            tooltip: 'Tutup',
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              backgroundColor: Colors.black45,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.close),
          ),
        ),
      ),
    );
  }

  Widget _buildHint() {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedOpacity(
          opacity: _faceVisible && _hairTipDone ? 0 : 1,
          duration: const Duration(milliseconds: 300),
          child: Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              _faceVisible
                  // The hijab can't cover loose hair next to it.
                  ? 'Ikat rambut panjang supaya hijab terlihat rapi'
                  : 'Arahkan wajah ke kamera',
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildColors() {
    return ColoredBox(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                _color.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _colors.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ColorSwatchButton(
                  color: _colors[i],
                  selected: _colors[i].id == _color.id,
                  onTap: () => _selectColor(_colors[i]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              child: PrimaryButton(
                label: 'Pilih Warna Ini',
                onPressed: () => Navigator.pop(context, _color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
