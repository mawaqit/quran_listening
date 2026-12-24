import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../extensions/theme_extension.dart';

/// Sizes, radii and spacing of the Listening redesign (prototype v98).
///
/// Colours come from the host app's theme so light and dark mode follow it;
/// [ListeningColors] only adds the accent tints the design uses.
abstract final class ListeningTokens {
  // Corner radii
  static const double radiusTile = 16;
  static const double radiusCard = 20;
  static const double radiusMiniPlayer = 22;
  static const double radiusSheet = 28;
  static const double radiusBottomSheet = 24;

  /// The most of the screen a bottom sheet takes.
  static const double maxSheetFraction = 0.85;
  static const double radiusSearch = 14;

  // Spacing
  static const double pagePadding = 16;
  static const double gapS = 8;
  static const double gapM = 12;
  static const double gapL = 16;
  static const double gapXL = 24;

  // Tap targets and controls
  static const double minTapTarget = 44;

  /// Top bar buttons: the app's 40px.
  static const double headerIcon = 40;
  static const double glassButton = 40;
  static const double downloadChip = 24;
  static const double playButtonLarge = 56;
  static const double reciterPhoto = 44;

  // Mini player
  static const double miniPlayerHeight = 64;
  static const double miniPlayerSideInset = 12;

  /// The prototype's mini sits at 82px over a 78px navbar: 4px above it.
  static const double miniPlayerAboveNavbar = 4;

  // Full player sheet height, as a fraction of the screen
  static const double playerSheetFraction = 0.6;

  // Glass
  static const double glassBlur = 10;
  static const double glassOpacity = 0.8;

  // Type
  static const double surahNameSize = 15;
  static const FontWeight surahNameWeight = FontWeight.w700;
  static const double subtitleSize = 13;
  static const double reciterNameSize = 16;

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 250);
}

/// Colours of the Listening redesign, exactly as the prototype defines them
/// for light and dark mode. They don't follow the host app's colour scheme:
/// only its brightness.
class ListeningColors {
  const ListeningColors._(this.isDark);

  factory ListeningColors.of(BuildContext context) =>
      ListeningColors._(context.isDark);

  final bool isDark;

  /// Screen background.
  Color get bg => isDark ? const Color(0xFF0D0A16) : const Color(0xFFF8F6FA);

  /// Brand, active states and links.
  Color get accent =>
      isDark ? const Color(0xFFB88EFF) : const Color(0xFF490094);

  /// Text and icons on [accent].
  Color get onAccent =>
      isDark ? const Color(0xFF1A0C33) : const Color(0xFFFFFFFF);

  /// Cards, tiles, search bars and chips.
  Color get raise => isDark ? const Color(0xFF1C182B) : const Color(0xFFEFEAF4);

  /// Glyph boxes and play discs on tiles.
  Color get raise2 =>
      isDark ? const Color(0xFF252038) : const Color(0xFFE6DDF0);

  /// Primary, secondary and tertiary text.
  Color get ink => isDark ? const Color(0xFFEEEAF6) : const Color(0xFF1E1A26);
  Color get ink2 => isDark ? const Color(0xFFC2BBD2) : const Color(0xFF4B4655);
  Color get ink3 => isDark ? const Color(0xFFA39CB6) : const Color(0xFF5F5870);

  /// Hairline borders.
  Color get hair => isDark ? const Color(0x14FFFFFF) : const Color(0x141E1A26);

  /// Error text and the offline icon.
  Color get bad => isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E);

  /// Destructive buttons.
  static const Color danger = Color(0xFFC62828);

  /// Info strips and pressed fills (`--tint`).
  Color get tint7 => accent.withValues(alpha: 0.07);

  /// Selected rows and pills (`--tint-2`).
  Color get tint12 => accent.withValues(alpha: isDark ? 0.14 : 0.12);

  /// The handle on top of the full player and the bottom sheets.
  Color get handle => ink3.withValues(alpha: 0.95);

  /// Rings, tracks and borders of selected rows (`--tint-3`).
  Color get tint22 => accent.withValues(alpha: isDark ? 0.26 : 0.22);

  // Glass: floating buttons and the mode switch.
  Color get glassFill =>
      isDark ? const Color(0x1FFFFFFF) : const Color(0xCCFFFFFF);
  Color get glassInk =>
      isDark ? const Color(0xFFF4F1FA) : const Color(0xFF1E1733);
  Color get glassLine =>
      isDark ? const Color(0x24FFFFFF) : const Color(0xB3FFFFFF);
  Color get glassEdge =>
      isDark ? const Color(0x14FFFFFF) : const Color(0x14281446);
  BoxShadow get glassShadow =>
      isDark
          ? const BoxShadow(
            color: Color(0x80000000),
            offset: Offset(0, 6),
            // CSS blur 18 / 16 (Flutter blurRadius = (b/2 - .5) / .577).
            blurRadius: 14.7,
            spreadRadius: -10,
          )
          : const BoxShadow(
            color: Color(0x47281050),
            offset: Offset(0, 6),
            blurRadius: 13,
            spreadRadius: -10,
          );

  // Background glow behind the top of the screen.
  /// Compact reciter header: `rgba(247,243,251,.86)` / `rgba(28,24,43,.82)`.
  Color get glass => isDark ? const Color(0xD11C182B) : const Color(0xDBF7F3FB);

  /// Skeleton shimmer: `--sk` / `--sk-2`.
  Color get sk => isDark ? const Color(0xFF1C182B) : const Color(0xFFECE5F3);
  Color get sk2 => isDark ? const Color(0xFF252038) : const Color(0xFFF5F1F9);

  /// Behind sheets and the player: `rgba(18,10,30,.42)` / `rgba(0,0,0,.6)`.
  Color get scrim => isDark ? const Color(0x99000000) : const Color(0x6B120A1E);

  Color get glow => isDark ? const Color(0xE66527B0) : const Color(0x999C27B0);

  // Continue listening card ("folio").
  Gradient get folio =>
      isDark
          ? const LinearGradient(colors: [Color(0xFF2B2242), Color(0xFF2B2242)])
          // `linear-gradient(135deg, …)`: a true 45° axis.
          : const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF5A12B4), Color(0xFF490094), Color(0xFF3B0079)],
            stops: [0, 0.55, 1],
            transform: CssAngleGradient(135),
          );
  BoxShadow get folioShadow =>
      isDark
          ? const BoxShadow(
            color: Color(0x8C000000),
            offset: Offset(0, 8),
            // CSS blur 20 / 34.
            blurRadius: 16.45,
            spreadRadius: -10,
          )
          : const BoxShadow(
            color: Color(0xBF490094),
            offset: Offset(0, 18),
            blurRadius: 28.6,
            spreadRadius: -18,
          );
  Color get folioInk =>
      isDark ? const Color(0xFFF3EEFB) : const Color(0xFFFFFFFF);
  Color get folioInk2 =>
      isDark ? const Color(0xFFC2B8D6) : const Color(0xC7FFFFFF);
  Color get folioAccent =>
      isDark ? const Color(0xFFB88EFF) : const Color(0xFFFFFFFF);
  Color get folioOnAccent =>
      isDark ? const Color(0xFF1A0C33) : const Color(0xFF490094);

  /// Mini player background: `radial-gradient(120% 140% at 0% 0%, #6d1fc4,
  /// #490094 55%, #33006a)`, the same in light and dark.
  static const Gradient miniPlayer = RadialGradient(
    center: Alignment.topLeft,
    radius: 1,
    colors: [Color(0xFF6D1FC4), Color(0xFF490094), Color(0xFF33006A)],
    stops: [0, 0.55, 1],
    transform: _EllipseFromTopLeft(1.2, 1.4),
  );
}

/// Stretches a [RadialGradient] of radius 1 centred at the top-left corner
/// into an ellipse of [rx] × width by [ry] × height, as CSS sizes
/// `radial-gradient(rx% ry% at 0% 0%, …)`.
/// CSS `linear-gradient(<angle>)` for a left-to-right [LinearGradient]:
/// turns the axis to [degrees] (0 = up, clockwise) and sizes it so the
/// corners land on 0% and 100%, as CSS does.
class CssAngleGradient extends GradientTransform {
  const CssAngleGradient(this.degrees);
  final double degrees;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final a = degrees * math.pi / 180;
    final length =
        (bounds.width * math.sin(a)).abs() +
        (bounds.height * math.cos(a)).abs();
    final c = bounds.center;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..rotateZ(a - math.pi / 2)
      ..scaleByDouble(length / bounds.width, 1, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

class _EllipseFromTopLeft extends GradientTransform {
  const _EllipseFromTopLeft(this.rx, this.ry);
  final double rx;
  final double ry;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    final side = bounds.shortestSide;
    if (side == 0) return Matrix4.identity();
    return Matrix4.identity()
      ..translateByDouble(bounds.left, bounds.top, 0, 1)
      ..scaleByDouble(rx * bounds.width / side, ry * bounds.height / side, 1, 1)
      ..translateByDouble(-bounds.left, -bounds.top, 0, 1);
  }
}
