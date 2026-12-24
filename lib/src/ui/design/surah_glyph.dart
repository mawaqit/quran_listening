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

  /// Al-Isra, Al-Adiyat and Al-Falaq: the font declares them 1024 units wide
  /// but draws them 1253, so without room they stick out on the right.
  static const _tooNarrow = {17, 98, 113};

  /// The missing width in em, with the 10 units the other names keep after
  /// the ink.
  static const _missingWidth = 239 / 1024;

  @override
  Widget build(BuildContext context) {
    final name = ExcludeSemantics(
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
    if (!_tooNarrow.contains(surahId)) return name;
    final width = MediaQuery.textScalerOf(context).scale(size) * _missingWidth;
    // On the right in both directions: that is where the ink spills.
    return Padding(padding: EdgeInsets.only(right: width), child: name);
  }
}
