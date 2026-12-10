import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_harness.dart';

/// A 375×667 phone at 135% text, in Arabic (RTL) and dark mode: no
/// overflow on the main screens.
void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  Future<void> pumpSmall(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(375, 667),
          textScaler: TextScaler.linear(1.35),
        ),
        child: Theme(
          data: ThemeData.dark(),
          child: env.app(screen, locale: const Locale('ar')),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('home', (tester) async {
    await tester.runAsync(
      () => env.history.record(
        reciterId: 2,
        mainReciterId: 2,
        surahId: 36,
        position: const Duration(seconds: 5),
        duration: const Duration(minutes: 9),
        force: true,
      ),
    );
    await pumpSmall(tester, const ListeningHome());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('listening_continue_card')), findsOneWidget);
  });

  testWidgets('reciter page', (tester) async {
    final group = env.controller.groups(env.reciters.reciters)[1];
    await pumpSmall(tester, ReciterPage(group: group));
    expect(tester.takeException(), isNull);
  });

  testWidgets('reciters index', (tester) async {
    await pumpSmall(tester, const RecitersIndexScreen());
    expect(tester.takeException(), isNull);
  });

  testWidgets('downloads', (tester) async {
    await pumpSmall(tester, const DownloadsScreen());
    expect(tester.takeException(), isNull);
  });
}
