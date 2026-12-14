import 'package:flutter/material.dart';

/// Brand palette lifted from the AnstheLabel website.
///
/// The layout follows a soft, card-based shop style: a warm cream canvas,
/// white rounded cards, a deep maroon for primary actions and peach for
/// highlight buttons.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF560024);
  static const Color primaryDark = Color(0xFF4A002A);
  static const Color primarySoft = Color(0xFF96516E);
  static const Color accent = Color(0xFFA65A6A);
  static const Color blush = Color(0xFFFBE9EB);
  static const Color peach = Color(0xFFF4D6CC);
  static const Color mutedRose = Color(0xFFDBB2B6);

  /// Warm off-white page background.
  static const Color cream = Color(0xFFFBF5F2);

  /// Light tint behind product photos.
  static const Color photoBg = Color(0xFFF4ECE8);

  static const Color surface = Colors.white;
  static const Color scaffold = cream;
  static const Color textPrimary = Color(0xFF1F1F1F);
  static const Color textSecondary = Color(0xFF666666);
  static const Color textMuted = Color(0xFF9B9B9B);
  static const Color border = Color(0xFFEDE3DF);
  static const Color divider = Color(0xFFF1E8E4);
  static const Color discount = Color(0xFFD81313);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );

  /// Soft drop shadow used by cards, the search bar and the bottom bar.
  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: primary.withValues(alpha: 0.06),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ];
}

/// Corner radii shared across the app.
class AppRadius {
  AppRadius._();

  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double pill = 100;
}
