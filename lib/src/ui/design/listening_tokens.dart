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
  static const double radiusSearch = 14;

  // Spacing
  static const double pagePadding = 16;
  static const double gapS = 8;
  static const double gapM = 12;
  static const double gapL = 16;
  static const double gapXL = 24;

  // Tap targets and controls
  static const double minTapTarget = 44;
  static const double headerIcon = 34;
  static const double glassButton = 40;
  static const double downloadChip = 24;
  static const double playButtonLarge = 56;
  static const double reciterPhoto = 44;

  // Mini player
  static const double miniPlayerHeight = 64;
  static const double miniPlayerSideInset = 12;
  static const double miniPlayerAboveNavbar = 10;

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
            blurRadius: 18,
            spreadRadius: -10,
          )
          : const BoxShadow(
            color: Color(0x47281050),
            offset: Offset(0, 6),
            blurRadius: 16,
            spreadRadius: -10,
          );

  // Background glow behind the top of the screen.
  Color get glow => isDark ? const Color(0xE66527B0) : const Color(0x999C27B0);

  // Continue listening card ("folio").
  Gradient get folio =>
      isDark
          ? const LinearGradient(colors: [Color(0xFF2B2242), Color(0xFF2B2242)])
          : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5A12B4), Color(0xFF490094), Color(0xFF3B0079)],
            stops: [0, 0.55, 1],
          );
  BoxShadow get folioShadow =>
      isDark
          ? const BoxShadow(
            color: Color(0x8C000000),
            offset: Offset(0, 8),
            blurRadius: 20,
            spreadRadius: -10,
          )
          : const BoxShadow(
            color: Color(0xBF490094),
            offset: Offset(0, 18),
            blurRadius: 34,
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

  /// Mini player background.
  static const Gradient miniPlayer = RadialGradient(
    center: Alignment(-0.8, -1),
    radius: 2.2,
    colors: [Color(0xFF6D1FC4), Color(0xFF490094), Color(0xFF33006A)],
  );
}
