import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_group.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/tiles.dart';

import '_fixtures.dart';
import '_harness.dart';

/// A reciter's name under the photo wraps between words, never inside one:
/// "Abdulrahman" must not end up as "Abdulrahma / n".
void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  for (final small in [false, true]) {
    testWidgets('avatar names keep words whole (small: $small)', (
      tester,
    ) async {
      const name = 'Abdulrahman Alsudaes';
      await tester.pumpWidget(
        env.app(
          Center(
            child: ListeningReciterAvatar(
              group: ReciterGroup(9, [recitation(9, name: name)]),
              small: small,
              onTap: () {},
            ),
          ),
        ),
      );
      await settle(tester);

      final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
      double lineOf(int offset) =>
          paragraph
              .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
              .dy;
      // "Abdulrahman" (0-10) on one line, "Alsudaes" (12-19) on the next.
      expect(lineOf(10), lineOf(0), reason: 'Abdulrahman is split');
      expect(lineOf(19), lineOf(12), reason: 'Alsudaes is split');
      expect(lineOf(12), greaterThan(lineOf(0)));
      expect(paragraph.didExceedMaxLines, isFalse);
    });
  }
}
