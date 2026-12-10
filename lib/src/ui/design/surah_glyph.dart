import 'package:flutter/material.dart';

/// A surah's name in calligraphy, from the host app's `surahName` font
/// (ligature `surahNNN`, the prototype's `glyph(n)`).
class SurahGlyph extends StatelessWidget {
  const SurahGlyph({
    super.key,
    required this.surahId,
    this.size = 28,
    this.color,
    this.lineHeight = 1,
  }) : assert(surahId >= 1 && surahId <= 114);

  final int surahId;
  final double size;
  final Color? color;

  /// CSS `line-height` of the glyph: 1 on cards and rows, .8 in the player.
  final double lineHeight;

  static String ligatureFor(int surahId) =>
      'surah${surahId.toString().padLeft(3, '0')}';

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        ligatureFor(surahId),
        textDirection: TextDirection.rtl,
        // One line at its natural width, like the prototype's `.sn`: in a
        // narrow box a wrap breaks the ligature and shows "سورة" under the
        // name.
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: TextStyle(
          fontFamily: 'surahName',
          fontSize: size,
          height: lineHeight,
          leadingDistribution: TextLeadingDistribution.even,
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
