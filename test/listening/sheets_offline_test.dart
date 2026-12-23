import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/common.dart'
    show debugListeningToast;
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart';

import '_fixtures.dart';
import '_harness.dart';

/// Offline, the Change reciter and missing surahs sheets grey out what can't
/// play, and stay open when it is tapped.
void main() {
  late ListeningTestEnv env;
  final toasts = <String>[];

  setUp(() async {
    toasts.clear();
    debugListeningToast = toasts.add;
    env = ListeningTestEnv();
    await env.setUp(
      reciterList: [
        recitation(1, name: 'Current'),
        recitation(2, name: 'Abbad'),
        recitation(3, name: 'Basit'),
        // Two recitations of one reciter.
        recitation(4, main: 40, name: 'Zaki'),
        recitation(5, main: 40, name: 'Zaki'),
        recitation(6, name: 'Partial', surahs: [1]),
      ],
    );
  });

  tearDown(() async {
    debugListeningToast = null;
    await env.tearDown();
  });

  /// Al-Fatihah by [reciterId] is on the device.
  Future<void> save(WidgetTester tester, int reciterId) =>
      tester.runAsync(() async {
        await ReciterHiveManager().recitationsBox.put(
          DownloadedRecitationPath,
          json.encode({
            '$reciterId': {'1': '/files/$reciterId.mp3'},
          }),
        );
        await env.downloads.loadDownloadedRecitations();
      });

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    await tester.pumpWidget(
      env.app(
        Builder(
          builder:
              (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> openChangeReciter(WidgetTester tester) => open(
    tester,
    (context) => showChangeReciterSheet(
      context,
      env.recitations.surahs.first,
      env.reciters.reciters.first,
    ),
  );

  Finder row(int id) => find.byKey(Key('other_reciter_$id'));
  double opacity(WidgetTester tester, int id) =>
      tester
          .widget<Opacity>(
            find.ancestor(of: row(id), matching: find.byType(Opacity)).first,
          )
          .opacity;

  testWidgets('reciters are greyed out offline, and follow the connection', (
    tester,
  ) async {
    await save(tester, 3);
    await openChangeReciter(tester);
    expect(opacity(tester, 2), 1);
    expect(
      tester.getTopLeft(row(2)).dy,
      lessThan(tester.getTopLeft(row(3)).dy),
    );

    env.controller.connectivity.reportFailure();
    await settle(tester);
    expect(opacity(tester, 2), 0.45);
    expect(opacity(tester, 3), 1, reason: 'saved on the device');
    // What can play comes first, as on the reciter page.
    expect(
      tester.getTopLeft(row(3)).dy,
      lessThan(tester.getTopLeft(row(2)).dy),
    );

    env.controller.connectivity.reportSuccess();
    await settle(tester);
    expect(opacity(tester, 2), 1);
  });

  testWidgets('tapping a greyed reciter keeps the sheet open', (tester) async {
    await openChangeReciter(tester);
    env.controller.connectivity.reportFailure();
    await settle(tester);
    await tester.tap(row(2));
    await settle(tester);
    expect(toasts, hasLength(1));
    expect(row(2), findsOneWidget);
  });

  testWidgets('offline, the saved recitation stands for its reciter', (
    tester,
  ) async {
    await save(tester, 5);
    await openChangeReciter(tester);
    expect(find.text('Zaki'), findsOneWidget);
    env.controller.connectivity.reportFailure();
    await settle(tester);
    expect(find.text('Zaki'), findsOneWidget);
    expect(opacity(tester, 5), 1);
  });

  testWidgets('tapping a greyed missing surah keeps the sheet open', (
    tester,
  ) async {
    await open(
      tester,
      (context) => showMissingSurahsSheet(context, env.reciters.reciters.last),
    );
    env.controller.connectivity.reportFailure();
    await settle(tester);
    await tester.tap(find.byKey(const Key('missing_surah_2')));
    await settle(tester);
    expect(toasts, hasLength(1));
    expect(find.byKey(const Key('missing_surah_2')), findsOneWidget);
  });
}
