import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/design/surah_glyph.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/tiles.dart';

import '../listening/_harness.dart';

/// The font declares three names narrower than they are drawn, so they stuck
/// out on the right: they get the missing room. (The test font draws every
/// name one em wide, as the real one declares these three.)
void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  for (final selected in [null, false, true]) {
    for (final rtl in [false, true]) {
      testWidgets('Al-Falaq lines up (selected: $selected, rtl: $rtl)', (
        tester,
      ) async {
        await tester.pumpWidget(
          env.app(
            locale: Locale(rtl ? 'ar' : 'en'),
            Column(
              children: [
                for (final id in [113, 114])
                  ListeningSurahTile(
                    surah: fakeSurahs()[id - 1],
                    subtitle: '',
                    selected: selected,
                    onTap: () {},
                  ),
              ],
            ),
          ),
        );
        await settle(tester);
        Rect ink(int id) => tester.getRect(find.text(SurahGlyph.glyphFor(id)));
        // How far the ink of 113 goes past its text box at 34px.
        const spill = 34 * 239 / 1024;
        if (rtl) {
          // The end is on the left, where the font is right.
          expect(ink(113).left, moreOrLessEquals(ink(114).left, epsilon: .1));
        } else {
          expect(
            ink(113).right + spill,
            moreOrLessEquals(ink(114).right, epsilon: .1),
          );
        }
      });
    }
  }

  testWidgets('only the three names get room', (tester) async {
    for (var id = 1; id <= 114; id++) {
      await tester.pumpWidget(
        env.app(Center(child: SurahGlyph(surahId: id, size: 100))),
      );
      final wide = tester.getSize(find.byType(SurahGlyph)).width > 101;
      expect(wide, [17, 98, 113].contains(id), reason: 'surah $id');
    }
  });
}
