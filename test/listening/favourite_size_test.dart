import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fixtures.dart';
import '_harness.dart';

/// On the home, favourite avatars are as large as the suggested cards and
/// line up with them.
void main() {
  late ListeningTestEnv env;

  Future<void> pumpHome(
    WidgetTester tester,
    double width, {
    List<String> favourites = const ['1', '2', '3', '4', '5'],
    double textScale = 1,
  }) async {
    env = ListeningTestEnv();
    await tester.runAsync(
      () => env.setUp(
        favouriteIds: favourites,
        reciterList: [
          for (var i = 1; i <= 20; i++)
            recitation(i, name: 'Abdulrahman Alsudaes $i'),
        ],
      ),
    );
    addTearDown(() => tester.runAsync(env.tearDown));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery.withClampedTextScaling(
        minScaleFactor: textScale,
        maxScaleFactor: textScale,
        // As in the app: its mode switch in place of the title.
        child: env.app(
          const ListeningHome(modeSwitch: SizedBox(width: 132, height: 48)),
        ),
      ),
    );
    await settle(tester);
  }

  Rect avatar(WidgetTester tester, int id) =>
      tester.getRect(find.byKey(Key('reciter_avatar_$id')));

  /// The suggested cards, in order.
  List<Rect> cards(WidgetTester tester) => [
    for (final e
        in find
            .byWidgetPredicate(
              (w) => switch (w.key) {
                ValueKey<String>(:final value) => value.startsWith(
                  'suggested_',
                ),
                _ => false,
              },
            )
            .evaluate())
      tester.getRect(find.byWidget(e.widget)),
  ]..sort((a, b) => a.left.compareTo(b.left));

  for (final (width, count) in [
    (320.0, 4),
    (360.0, 4),
    (390.0, 5),
    (411.0, 5),
    (430.0, 5),
    (800.0, 10),
  ]) {
    testWidgets('favourites line up with the suggested cards at $width', (
      tester,
    ) async {
      await pumpHome(tester, width);
      final suggested = cards(tester);
      // As many as fit, from margin to margin, with nothing to scroll.
      expect(suggested, hasLength(count));
      expect(suggested.first.left, moreOrLessEquals(16, epsilon: .5));
      expect(suggested.last.right, moreOrLessEquals(width - 16, epsilon: .5));
      expect(suggested.first.width, inInclusiveRange(64, 78));
      expect(
        suggested.first.height,
        moreOrLessEquals(suggested.first.width, epsilon: .5),
      );
      for (var i = 0; i < 4; i++) {
        final box = avatar(tester, i + 1);
        expect(box.left, moreOrLessEquals(suggested[i].left, epsilon: .5));
        expect(box.width, moreOrLessEquals(suggested[i].width, epsilon: .5));
      }
      final photo = tester.getSize(
        find
            .descendant(
              of: find.byKey(const Key('reciter_avatar_1')),
              matching: find.byType(ReciterPhoto),
            )
            .first,
      );
      // 3px of ring around it.
      expect(
        photo.width + 6,
        moreOrLessEquals(suggested.first.width, epsilon: .5),
      );
    });
  }

  testWidgets('the Add avatar has the same size', (tester) async {
    await pumpHome(tester, 390, favourites: const []);
    final add = tester.getRect(find.byKey(const Key('favourites_add')));
    final card = cards(tester).first;
    expect(add.left, moreOrLessEquals(card.left, epsilon: .5));
    expect(add.width, moreOrLessEquals(card.width, epsilon: .5));
  });

  testWidgets('large text does not cut the names', (tester) async {
    await pumpHome(tester, 390, textScale: 1.6);
    expect(tester.takeException(), isNull);
    final shelf = tester.getRect(
      find
          .ancestor(
            of: find.byKey(const Key('reciter_avatar_1')),
            matching: find.byType(ListView),
          )
          .first,
    );
    expect(avatar(tester, 1).bottom, lessThanOrEqualTo(shelf.bottom));
  });
}
