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
  const ListeningColors._(this.accent, this.isDark);

  factory ListeningColors.of(BuildContext context) =>
      ListeningColors._(context.colorScheme.primary, context.isDark);

  final Color accent;
  final bool isDark;

  /// Fills of tinted chips and download circles.
  Color get tint7 => accent.withValues(alpha: isDark ? 0.16 : 0.07);

  /// Pressed and selected fills.
  Color get tint12 => accent.withValues(alpha: isDark ? 0.24 : 0.12);

  /// Rings and thin borders.
  Color get tint22 => accent.withValues(alpha: isDark ? 0.40 : 0.22);
}
