import 'package:flutter/material.dart';

/// A surah's name in calligraphy, from the host app's `surahName` font.
///
/// The font draws each name alone at U+E000 + the surah number (U+E000
/// itself is the word "سورة"). The `surahNNN` ligature is avoided: it can
/// come out with "سورة" under the name.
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

  static String glyphFor(int surahId) => String.fromCharCode(0xE000 + surahId);

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Text(
        glyphFor(surahId),
        textDirection: TextDirection.rtl,
        // One line at its natural width, like the prototype's `.sn`.
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: TextStyle(
          fontFamily: 'surahName',
          fontSize: size,
          height: lineHeight,
          leadingDistribution: TextLeadingDistribution.even,
          color: color ?? DefaultTextStyle.of(context).style.color,
        ),
      ),
    );
  }
}
