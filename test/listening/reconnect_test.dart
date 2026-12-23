import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/tiles.dart';

import '_harness.dart';

/// Rows already on screen must follow the connection: greyed out when it
/// drops, normal again when it is back, without scrolling or playing first.
void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  bool dimmed(WidgetTester tester, String key) =>
      tester.widget<ListeningSurahTile>(find.byKey(Key(key))).dimmed;

  Future<void> expectFollowsConnection(WidgetTester tester, String row) async {
    expect(dimmed(tester, row), isFalse);

    env.controller.connectivity.reportFailure();
    await settle(tester);
    expect(dimmed(tester, row), isTrue, reason: 'offline');

    env.controller.connectivity.reportSuccess();
    await settle(tester);
    expect(dimmed(tester, row), isFalse, reason: 'back online');
  }

  testWidgets('reciter page rows follow the connection', (tester) async {
    await tester.pumpWidget(
      env.app(ReciterPage(group: ReciterGroup(1, [fakeReciters().first]))),
    );
    await settle(tester);
    await expectFollowsConnection(tester, 'reciter_surah_1');
  });

  testWidgets('missing surahs sheet rows follow the connection', (
    tester,
  ) async {
    await tester.pumpWidget(
      env.app(
        Builder(
          builder:
              (context) => TextButton(
                onPressed:
                    () => showMissingSurahsSheet(context, fakeReciters()[1]),
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
    await expectFollowsConnection(tester, 'missing_surah_3');
  });
}
