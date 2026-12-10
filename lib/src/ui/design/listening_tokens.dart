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

/// Accent tints used across the Listening screens.
class ListeningColors {
  const ListeningColors._(this.accent, this.isDark, this._scheme);

  factory ListeningColors.of(BuildContext context) => ListeningColors._(
    context.colorScheme.primary,
    context.isDark,
    context.colorScheme,
  );

  final Color accent;
  final bool isDark;
  final ColorScheme _scheme;

  /// Cards, tiles, search bars and chips.
  Color get raise => _scheme.surfaceContainer;

  /// Glyph boxes and play discs on tiles.
  Color get raise2 => _scheme.surfaceContainerHighest;

  /// Primary, secondary and tertiary text.
  Color get ink => _scheme.onSurface;
  Color get ink2 => _scheme.onSurface.withValues(alpha: 0.78);
  Color get ink3 => _scheme.onSurfaceVariant;

  /// Text and icons on [accent].
  Color get onAccent => _scheme.onPrimary;

  /// Error text and the offline icon.
  Color get bad => isDark ? const Color(0xFFFFB4AB) : const Color(0xFFB3261E);

  /// Destructive buttons.
  static const Color danger = Color(0xFFC62828);

  /// Continue listening card ("folio") and mini player backgrounds.
  Gradient get folio =>
      isDark
          ? const LinearGradient(colors: [Color(0xFF2B2242), Color(0xFF2B2242)])
          : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5A12B4), Color(0xFF490094), Color(0xFF3B0079)],
            stops: [0, 0.55, 1],
          );
  static const Gradient miniPlayer = RadialGradient(
    center: Alignment(-0.8, -1),
    radius: 2.2,
    colors: [Color(0xFF6D1FC4), Color(0xFF490094), Color(0xFF33006A)],
  );

  /// Fills of tinted chips and download circles.
  Color get tint7 => accent.withValues(alpha: isDark ? 0.16 : 0.07);

  /// Pressed and selected fills.
  Color get tint12 => accent.withValues(alpha: isDark ? 0.24 : 0.12);

  /// Rings and thin borders.
  Color get tint22 => accent.withValues(alpha: isDark ? 0.40 : 0.22);
}
