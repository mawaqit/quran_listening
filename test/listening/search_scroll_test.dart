import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart';

import '_fixtures.dart';
import '_harness.dart';

/// Searching a list that was scrolled down must show the first result, not
/// keep the old scroll with the first results above the screen.
void main() {
  late ListeningTestEnv env;

  setUp(() async => env = ListeningTestEnv());
  tearDown(() => env.tearDown());

  /// A 360 wide phone with the keyboard open, [visible] left above it, and
  /// the bottom inset the app adds for its navbar.
  void phone(WidgetTester tester, {double visible = 428, double navbar = 0}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(360, visible + 372);
    tester.view.viewInsets = const FakeViewPadding(bottom: 372);
    tester.view.padding = FakeViewPadding(bottom: navbar);
    addTearDown(tester.view.reset);
  }

  Future<void> scrollDown(WidgetTester tester, Finder list) async {
    await tester.drag(list, const Offset(0, -900));
    await settle(tester);
  }

  Future<void> search(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField).last, text);
    await settle(tester);
  }

  /// [row] is whole and right under the search field.
  void expectFirstUnderSearch(WidgetTester tester, String row, Finder bar) {
    final first = find.byKey(Key(row));
    expect(first, findsOneWidget, reason: '$row is above the screen');
    final gap = tester.getTopLeft(first).dy - tester.getRect(bar).bottom;
    expect(gap, greaterThanOrEqualTo(0), reason: '$row is cut');
  }

  Finder field() => find.byType(TextField).last;

  group('Reciter page', () {
    late Finder list;
    final bar = find.byKey(const Key('reciter_surah_search'));

    Future<void> open(WidgetTester tester) async {
      list = find.byType(CustomScrollView);
      await tester.pumpWidget(
        env.app(ReciterPage(group: ReciterGroup(1, [fakeReciters().first]))),
      );
      await settle(tester);
      await scrollDown(tester, list);
    }

    setUp(() => env.setUp());

    testWidgets('many results: the first one shows, header stays compact', (
      tester,
    ) async {
      phone(tester);
      await open(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsOneWidget);
      await search(tester, 'Surah');
      expectFirstUnderSearch(tester, 'reciter_surah_2', bar);
      expect(find.byKey(const Key('reciter_compact_header')), findsOneWidget);
    });

    testWidgets('one result on a short screen is not cut', (tester) async {
      phone(tester, navbar: 100);
      await open(tester);
      await search(tester, 'Surah 24');
      expectFirstUnderSearch(tester, 'reciter_surah_24', bar);
    });

    testWidgets('clearing the search shows the list from its start', (
      tester,
    ) async {
      phone(tester);
      await open(tester);
      await search(tester, 'Surah');
      await scrollDown(tester, list);
      await search(tester, '');
      expectFirstUnderSearch(tester, 'reciter_surah_1', bar);
    });

    testWidgets('searching from the top keeps the full header', (tester) async {
      phone(tester);
      await tester.pumpWidget(
        env.app(ReciterPage(group: ReciterGroup(1, [fakeReciters().first]))),
      );
      await settle(tester);
      await search(tester, 'Surah');
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
    });
  });

  testWidgets('Reciters: the first match shows', (tester) async {
    await tester.runAsync(
      () => env.setUp(
        reciterList: [
          for (var i = 10; i < 60; i++) recitation(i, name: 'Reciter $i'),
        ],
      ),
    );
    phone(tester);
    await tester.pumpWidget(env.app(const RecitersIndexScreen()));
    await settle(tester);
    final list = find.byType(CustomScrollView);
    await scrollDown(tester, list);
    await search(tester, 'Reciter');
    expect(tester.state<ScrollableState>(_scrollable(list)).position.pixels, 0);
  });

  testWidgets('Downloads: the first match shows', (tester) async {
    await tester.runAsync(() async {
      await env.setUp();
      await ReciterHiveManager().recitationsBox.put(
        DownloadedRecitationPath,
        json.encode({
          '1': {for (var i = 2; i < 40; i++) '$i': '${env.dir.path}/$i.mp3'},
        }),
      );
      await env.downloads.loadDownloadedRecitations();
    });
    phone(tester);
    await tester.pumpWidget(env.app(const DownloadsScreen()));
    await settle(tester);
    final list = find.byType(ListView);
    await scrollDown(tester, list);
    await search(tester, 'Surah');
    expect(tester.state<ScrollableState>(_scrollable(list)).position.pixels, 0);
  });

  testWidgets('Missing surahs sheet: typing on shows the first match', (
    tester,
  ) async {
    await tester.runAsync(() => env.setUp());
    phone(tester);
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
    expect(field(), findsOneWidget);
    final list = find.byType(ListView);
    // The first letter opens the sheet to full height, from the top; it is
    // typing on after scrolling the matches that has to go back up.
    await search(tester, 'Sura');
    await scrollDown(tester, list);
    await search(tester, 'Surah');
    expect(tester.state<ScrollableState>(_scrollable(list)).position.pixels, 0);
  });
}

Finder _scrollable(Finder list) =>
    find.descendant(of: list, matching: find.byType(Scrollable)).first;
