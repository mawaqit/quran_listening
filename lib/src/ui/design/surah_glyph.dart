import 'package:flutter/material.dart';

/// A surah's name in calligraphy, from the host app's `surahName` font
/// (ligature `surahNNN` followed by U+E000, as in the reading banner).
class SurahGlyph extends StatelessWidget {
  const SurahGlyph({
    super.key,
    required this.surahId,
    this.size = 28,
    this.color,
  }) : assert(surahId >= 1 && surahId <= 114);

  final int surahId;
  final double size;
  final Color? color;

  static String ligatureFor(int surahId) =>
      'surah${surahId.toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        ligatureFor(surahId),
        textScaler: TextScaler.noScaling,
        textDirection: TextDirection.rtl,
        style: TextStyle(
          fontFamily: 'surahName',
          fontSize: size,
          height: 1.2,
          color: color ?? DefaultTextStyle.of(context).style.color,
          // Same spacing fix the reading banner uses for these three names.
          letterSpacing:
              surahId == 17 || surahId == 98 || surahId == 113
                  ? size * 0.27
                  : 0,
        ),
      ),
    );
  }
}
