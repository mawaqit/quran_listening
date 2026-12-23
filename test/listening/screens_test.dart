import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import 'package:mawaqit_quran_listening/src/ui/listening/common.dart'
    show ListeningCheckCircle, ListeningPrimaryButton, debugListeningToast;

import 'package:mawaqit_quran_listening/src/ui/design/listening_icons.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart'
    show showChangeReciterSheet;

import '_fixtures.dart';
import '_harness.dart';

void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  Future<void> saveDownload(int reciterId, int surahId) async {
    final f = File('${env.dir.path}/$reciterId-$surahId.mp3')
      ..writeAsStringSync('x');
    final raw =
        json.decode(ReciterHiveManager().getDownloadedRecitation())
            as Map<String, dynamic>;
    (raw['$reciterId'] ??= <String, dynamic>{})['$surahId'] = f.path;
    await ReciterHiveManager().recitationsBox.put(
      DownloadedRecitationPath,
      json.encode(raw),
    );
    await env.downloads.loadDownloadedRecitations();
  }

  group('Listening home', () {
    testWidgets(
      'first visit: Start listening card, empty favourites and downloads',
      (tester) async {
        await tester.pumpWidget(env.app(const ListeningHome()));
        await settle(tester);
        final card = find.byKey(const Key('listening_continue_card'));
        expect(card, findsOneWidget);
        expect(
          find.descendant(of: card, matching: find.text('Start listening')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('Al-Fatihah')),
          findsOneWidget,
        );
        // The top suggested reciter.
        expect(
          find.descendant(of: card, matching: find.text('Mishary Alafasy')),
          findsOneWidget,
        );
        expect(find.text('Continue listening'), findsNothing);
        expect(find.text('Your favorites'), findsOneWidget);
        expect(find.byKey(const Key('favourites_add')), findsOneWidget);
        expect(find.text('Suggested reciters'), findsOneWidget);
        expect(find.text('Recently played'), findsNothing);
        await tester.scrollUntilVisible(
          find.byKey(const Key('home_downloads_empty')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('No surahs downloaded. Browse reciters to get started.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('listening_home_downloads')), findsNothing);
        expect(find.byKey(const Key('listening_home_search')), findsOneWidget);
      },
    );

    testWidgets('the favourites Add avatar opens the reciters list', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      await tester.tap(find.byKey(const Key('favourites_add')));
      await settle(tester);
      expect(find.byType(RecitersIndexScreen), findsOneWidget);
    });

    testWidgets('Browse reciters in empty downloads opens the reciters list', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(412, 915);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      final browse = find.byKey(const Key('home_downloads_browse'));
      await tester.scrollUntilVisible(
        browse,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(browse);
      await settle(tester);
      expect(find.byType(RecitersIndexScreen), findsOneWidget);
    });

    testWidgets('a favourite replaces the Add avatar', (tester) async {
      await tester.runAsync(() => env.favourites.addReciterToFavorite('3'));
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      expect(find.byKey(const Key('favourites_add')), findsNothing);
      expect(find.byKey(const Key('reciter_avatar_3')), findsOneWidget);
    });

    testWidgets('the shell draws its overlay above the screens', (
      tester,
    ) async {
      await tester.pumpWidget(
        env.app(
          const ListeningShell(
            home: SizedBox.expand(),
            overlay: Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Text('overlay'),
            ),
          ),
        ),
      );
      await settle(tester);
      expect(find.text('overlay'), findsOneWidget);
    });

    testWidgets('names follow a language change while a surah plays', (
      tester,
    ) async {
      final reciter = fakeReciters().first;
      env.audio
        ..playingRecitor = reciter
        ..playingChapter = fakeSurahs()[35];
      await tester.pumpWidget(
        env.app(
          const Stack(
            children: [
              ListeningHome(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ListeningMiniPlayer(),
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      final card = find.byKey(const Key('listening_continue_card'));
      final mini = find.byKey(const Key('listening_mini_player'));
      expect(
        find.descendant(of: card, matching: find.text('Ya-Sin')),
        findsOneWidget,
      );

      // The lists reload in Arabic; the player keeps its old objects.
      env.reciters
        ..reciters = [
          for (final r in env.reciters.reciters)
            r.id == reciter.id ? r.copyWith(reciterName: 'مشاري العفاسي') : r,
        ]
        ..notifyListeners();
      env.recitations.useSurahs([
        for (final s in fakeSurahs()) s.id == 36 ? s.copyWith(name: 'يس') : s,
      ]);
      await settle(tester);

      for (final where in [card, mini]) {
        expect(
          find.descendant(of: where, matching: find.text('يس')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: where,
            matching: find.textContaining('مشاري العفاسي'),
          ),
          findsWidgets,
        );
      }
      expect(find.text('Ya-Sin'), findsNothing);
    });

    testWidgets('a loaded surah shows the mini player', (tester) async {
      env.audio
        ..playingRecitor = fakeReciters().first
        ..playingChapter = fakeSurahs()[35];
      await tester.pumpWidget(
        env.app(
          const Stack(
            children: [
              ListeningHome(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ListeningMiniPlayer(),
              ),
            ],
          ),
        ),
      );
      await settle(tester);
      final mini = find.byKey(const Key('listening_mini_player'));
      expect(mini, findsOneWidget);
      expect(
        find.descendant(of: mini, matching: find.text('Ya-Sin')),
        findsOneWidget,
      );
      // Paused: "reciter · Paused", Close at the end.
      expect(
        find.descendant(
          of: mini,
          matching: find.text('Mishary Alafasy · Paused'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('mini_end_button')), findsOneWidget);
    });

    testWidgets('See all opens Downloads even with one download', (
      tester,
    ) async {
      await tester.runAsync(() => saveDownload(1, 1));
      await tester.pumpWidget(
        env.app(const ListeningShell(home: ListeningHome())),
      );
      await settle(tester);
      // The last one: Suggested reciters has one too.
      final seeAll = find.text('See all').last;
      await tester.ensureVisible(seeAll);
      await settle(tester);
      await tester.tap(seeAll);
      await settle(tester);
      expect(find.byType(DownloadsScreen), findsOneWidget);
      expect(find.byKey(const Key('downloads_select')), findsOneWidget);
    });

    testWidgets('coming back to the tab reopens the screen the user left', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(412, 915);
      addTearDown(tester.view.reset);
      for (var i = 1; i <= 5; i++) {
        await tester.runAsync(() => saveDownload(1, i));
      }
      final shown = ValueNotifier(true);
      await tester.pumpWidget(
        env.app(
          ValueListenableBuilder<bool>(
            valueListenable: shown,
            // Leaving the tab throws the Listening page away, like the app's
            // PageView does.
            builder:
                (_, on, __) =>
                    on ? const QuranListeningPage() : const SizedBox.shrink(),
          ),
        ),
      );
      await settle(tester);
      expect(find.text('Downloaded surahs'), findsOneWidget);
      await tester.ensureVisible(find.text('See all').last);
      await settle(tester);
      await tester.tap(find.text('See all').last);
      await settle(tester);
      expect(find.byType(DownloadsScreen), findsOneWidget);

      shown.value = false;
      await settle(tester);
      expect(find.byType(DownloadsScreen), findsNothing);
      shown.value = true;
      await settle(tester);
      expect(find.byType(DownloadsScreen), findsOneWidget);

      // Back from Downloads, then away and back: the home again.
      await tester.tap(find.byKey(const Key('listening_screen_back')));
      await settle(tester);
      shown.value = false;
      await settle(tester);
      shown.value = true;
      await settle(tester);
      expect(find.byType(DownloadsScreen), findsNothing);
      expect(find.text('Suggested reciters'), findsOneWidget);
    });

    testWidgets('suggested names wrap between words, at one size', (
      tester,
    ) async {
      // The test font is one em per letter: with text this small a card's
      // name fits 11 letters at 12px.
      tester.platformDispatcher.textScaleFactorTestValue = 0.45;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      env.reciters.reciters = [
        recitation(1, main: 1, name: 'Abdulrahmanx Alsudaes'),
        recitation(2, main: 2, name: 'Saud Al-Shuraim'),
        recitation(3, main: 3, name: 'Maher Al Meaqli'),
        recitation(4, main: 4, name: 'Mishary Alafasi'),
      ];
      env.controller.popularMainReciterIds = [1, 2, 3, 4];
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);

      final names = [
        for (final id in [1, 2, 3, 4])
          tester.renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(Key('suggested_$id')),
              matching: find.byType(RichText),
            ),
          ),
      ];
      // One size for all, smaller than 12 so the 12-letter word fits.
      final sizes = {for (final p in names) p.text.style?.fontSize};
      expect(sizes, hasLength(1));
      expect(sizes.single, lessThan(12));

      for (final p in names) {
        final text = p.text.toPlainText();
        var at = 0;
        for (final word in text.split(' ')) {
          final boxes = p.getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + word.length),
          );
          expect(
            boxes.map((b) => b.top).toSet(),
            hasLength(1),
            reason: '"$word" of "$text" is split over two lines',
          );
          at += word.length + 1;
        }
      }
    });

    testWidgets('the mode switch hands Reading back to the host', (
      tester,
    ) async {
      var reading = 0;
      await tester.pumpWidget(
        env.app(QuranListeningPage(onReadingSelected: () => reading++)),
      );
      await settle(tester);
      expect(find.byKey(const Key('listening_mode_switch')), findsOneWidget);
      await tester.tap(find.byKey(const Key('listening_mode_reading')));
      expect(reading, 1);
    });

    testWidgets('Continue card uses the design colours in dark mode', (
      tester,
    ) async {
      await tester.runAsync(
        () => env.history.record(
          reciterId: 3,
          mainReciterId: 3,
          surahId: 36,
          position: const Duration(seconds: 40),
          duration: const Duration(minutes: 12),
          force: true,
        ),
      );
      await tester.pumpWidget(env.app(const ListeningHome(), dark: true));
      await settle(tester);
      final title = tester.widget<Text>(find.text('Suggested reciters'));
      expect(title.style?.color, const Color(0xFFEEEAF6));
    });

    testWidgets('history shows Continue listening, no Recently played', (
      tester,
    ) async {
      await tester.runAsync(
        () => env.history.record(
          reciterId: 3,
          mainReciterId: 3,
          surahId: 36,
          position: const Duration(seconds: 40),
          duration: const Duration(minutes: 12),
          force: true,
        ),
      );
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      expect(find.byKey(const Key('listening_continue_card')), findsOneWidget);
      expect(find.text('Continue listening'), findsOneWidget);
      expect(find.text('Ya-Sin'), findsOneWidget);
      // The design has no Recently played shelf.
      expect(find.text('Recently played'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Suggested reciters'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Suggested reciters'), findsOneWidget);
    });

    /// Offline the home keeps the online sections, downloads or not.
    Future<void> pumpOfflineHome(WidgetTester tester) async {
      // Tall enough to build every section.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 1400);
      addTearDown(tester.view.reset);
      env.online = false;
      await tester.pumpWidget(env.app(const ListeningHome()));
      await tester.runAsync(() => env.controller.connectivity.refresh());
      await settle(tester);
      expect(find.byKey(const Key('listening_offline_strip')), findsOneWidget);
      expect(find.byKey(const Key('favourites_add')), findsOneWidget);
      expect(find.text('Suggested reciters'), findsOneWidget);
      expect(find.text('Downloaded surahs'), findsOneWidget);
      expect(find.text('Available offline'), findsNothing);
    }

    testWidgets('offline with downloads: the online sections and the strip', (
      tester,
    ) async {
      await tester.runAsync(() => saveDownload(1, 18));
      await pumpOfflineHome(tester);
      expect(find.byKey(const Key('downloaded_card_1_18')), findsOneWidget);
      expect(
        find.textContaining('Downloaded surahs still play'),
        findsOneWidget,
      );
    });

    testWidgets('offline without downloads: the same, no word of downloads', (
      tester,
    ) async {
      await pumpOfflineHome(tester);
      expect(find.byKey(const Key('home_downloads_empty')), findsOneWidget);
      expect(find.text('You’re offline.'), findsOneWidget);
      expect(find.textContaining('still play'), findsNothing);
    });

    testWidgets('downloaded cards: the same calligraphy box for every surah', (
      tester,
    ) async {
      await tester.runAsync(() async {
        for (final id in [113, 114, 1, 109]) {
          await saveDownload(1, id);
        }
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 1400);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      for (final id in [113, 114, 1, 109]) {
        final box = tester.getRect(find.byKey(Key('downloaded_glyph_$id')));
        final card = tester.getRect(find.byKey(Key('downloaded_card_1_$id')));
        expect(box.size, const Size(56, 40), reason: 'surah $id');
        expect(box.left - card.left, 8, reason: 'surah $id');
      }
    });

    testWidgets('failed reciters show the error card with Retry', (
      tester,
    ) async {
      env.reciters
        ..reciters = []
        ..state = RecitersScreenState.failed;
      await tester.pumpWidget(env.app(const ListeningHome()));
      await settle(tester);
      expect(find.byKey(const Key('listening_reciters_error')), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Reciter page', () {
    ReciterGroup group(int id) => env.controller
        .groups(env.reciters.reciters)
        .firstWhere((g) => g.primary.id == id);

    testWidgets('Download all keeps its label whole next to the chip', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Two recitations of one reciter: the recitation chip shows.
      env.reciters.reciters = [
        recitation(10, main: 1, name: 'Maher Al Meaqli'),
        recitation(11, main: 1, name: 'Maher Al Meaqli', surahs: [1, 2]),
      ];
      await tester.runAsync(() => saveDownload(10, 1));
      // The test font is a square per letter: smaller text so the pill's
      // label, "1/114" and icon fit in 60% of the row (not in half of it).
      await tester.pumpWidget(
        env.app(
          Builder(
            builder:
                (context) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: const TextScaler.linear(0.6)),
                  child: ReciterPage(group: group(10)),
                ),
          ),
        ),
      );
      await settle(tester);
      expect(find.byKey(const Key('reciter_recitation_chip')), findsOneWidget);
      final pill = find.byKey(const Key('reciter_download_all'));
      expect(
        find.descendant(of: pill, matching: find.text('1/114')),
        findsOneWidget,
      );
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.descendant(of: pill, matching: find.text('Download all')),
          matching: find.byType(RichText),
        ),
      );
      expect(
        label.size.width,
        greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity) - 0.5),
        reason: '"Download all" is cut',
      );
    });

    testWidgets('partial reciter lists its surahs and the missing card', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(2))));
      await settle(tester);
      expect(find.text('Partial Reciter'), findsWidgets);
      expect(find.byKey(const Key('reciter_surah_1')), findsOneWidget);
      expect(find.byKey(const Key('reciter_surah_18')), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('missing_surahs_card')),
        200,
        scrollable:
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
      );
      expect(find.text('Can’t find a surah?'), findsOneWidget);
      expect(
        find.text(
          '111 surahs aren’t recorded by this reciter. Listen to those with another reciter.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('opening the playing reciter scrolls to the playing surah', (
      tester,
    ) async {
      env.audio
        ..playingRecitor = fakeReciters().first
        ..playingChapter = fakeSurahs()[59];
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      final row = find.byKey(const Key('reciter_surah_60'));
      expect(row, findsOneWidget);
      final view = tester.getRect(find.byType(CustomScrollView));
      final rect = tester.getRect(row);
      expect(rect.top, greaterThanOrEqualTo(view.top));
      expect(rect.bottom, lessThanOrEqualTo(view.bottom));
      expect(find.byKey(const Key('reciter_surah_1')), findsNothing);
    });

    testWidgets('searching an unrecorded surah explains it', (tester) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(2))));
      await settle(tester);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('reciter_surah_search')),
          matching: find.byType(TextField),
        ),
        'kahf',
      );
      await settle(tester);
      expect(
        find.text('Al-Kahf isn’t recorded by this reciter'),
        findsOneWidget,
      );
      expect(find.text('See reciters'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('reciter_surah_search')),
          matching: find.byType(TextField),
        ),
        'zzzz',
      );
      await settle(tester);
      expect(find.text('No surah matches “zzzz”'), findsOneWidget);
    });

    testWidgets('missing card opens the sheet of unrecorded surahs', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(2))));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('missing_surahs_card')),
        200,
        scrollable:
            find
                .descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
      );
      await tester.ensureVisible(find.byKey(const Key('missing_surahs_card')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('missing_surahs_card')));
      await settle(tester);
      expect(find.text('Listen with another reciter'), findsOneWidget);
      expect(find.byKey(const Key('missing_surah_3')), findsOneWidget);
      expect(find.byKey(const Key('missing_surah_36')), findsNothing);
    });

    testWidgets('change-reciter sheet: header counts the matches', (
      tester,
    ) async {
      await tester.pumpWidget(
        env.app(
          Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => showChangeReciterSheet(
                        context,
                        env.recitations.surahs.first,
                        env.reciters.reciters[1],
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(find.text('2 reciters'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Sudays');
      await settle(tester);
      expect(find.text('1 reciter'), findsOneWidget);
      expect(find.textContaining('Sudais'), findsOneWidget);
      expect(find.textContaining('Alafasy'), findsNothing);

      await tester.enterText(find.byType(TextField).last, '');
      await settle(tester);
      expect(find.text('2 reciters'), findsOneWidget);
    });

    testWidgets('scrolling swaps the full header for the compact bar', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
      expect(find.byKey(const Key('reciter_compact_header')), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await settle(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsOneWidget);
      expect(find.byKey(const Key('reciter_download_all')), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
      await settle(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsNothing);
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
    });

    testWidgets('a quick return to the top still brings the full header back', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 50));
      // Back at the top while the header is still switching.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 600));
      await settle(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsNothing);
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
    });

    testWidgets('the header follows the drag, then settles open or closed', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      final list = find.byType(CustomScrollView);
      double offset() =>
          tester.widget<CustomScrollView>(list).controller!.offset;

      // Held a little way up: in between, the full header still showing.
      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, -30));
      await gesture.moveBy(const Offset(0, -10));
      await tester.pump();
      expect(offset(), greaterThan(0));
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);

      // Let go before half way: back open.
      await gesture.up();
      await settle(tester);
      expect(offset(), 0);
      expect(find.byKey(const Key('reciter_compact_header')), findsNothing);

      // Most of the way: settles collapsed, the full header gone.
      await tester.drag(list, const Offset(0, -150));
      await settle(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsOneWidget);
      expect(find.byKey(const Key('reciter_download_all')), findsNothing);
    });

    testWidgets('tapping the compact bar expands it and scrolls up', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await settle(tester);
      await tester.tap(find.byKey(const Key('reciter_compact_header')));
      await settle(tester);
      expect(find.byKey(const Key('reciter_compact_header')), findsNothing);
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
    });

    testWidgets('bulk pill: count at the start, cancel disc at the end', (
      tester,
    ) async {
      env.downloads = _BulkRunning();
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      final pill = tester.getRect(
        find.byKey(const Key('reciter_bulk_progress')),
      );
      final text = tester.getRect(find.text('1/114', findRichText: true));
      final disc = tester.getRect(find.byKey(const Key('reciter_bulk_cancel')));
      expect(pill.width, greaterThanOrEqualTo(168));
      expect(text.left - pill.left, moreOrLessEquals(20, epsilon: 0.5));
      // The 28px disc (centred in its 40px tap box) ends 8px from the edge.
      expect(
        pill.right - (disc.center.dx + 14),
        moreOrLessEquals(8, epsilon: 0.5),
      );
      expect(disc.center.dy, moreOrLessEquals(pill.center.dy, epsilon: 0.5));
    });

    testWidgets('complete reciter has Download all and no missing card', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      expect(find.byKey(const Key('reciter_download_all')), findsOneWidget);
      expect(find.byKey(const Key('missing_surahs_card')), findsNothing);
    });

    testWidgets('player download ring has a cross that cancels', (
      tester,
    ) async {
      final toasts = <String>[];
      debugListeningToast = toasts.add;
      addTearDown(() => debugListeningToast = null);
      env.audio
        ..playingRecitor = fakeReciters().first
        ..playingChapter = fakeSurahs()[35];
      env.downloads.inProgressSurahs['1'] = {'36': 0.4};
      await tester.pumpWidget(env.app(const ListeningFullPlayer()));
      await settle(tester);
      final button = find.byKey(const Key('player_download'));
      expect(
        find.descendant(
          of: button,
          matching: find.byIcon(ListeningIcons.close),
        ),
        findsOneWidget,
      );
      await tester.tap(button);
      await tester.pump();
      expect(toasts.single, contains('cancelled'));
    });

    testWidgets('RTL player: times follow the seek bar, handle points down', (
      tester,
    ) async {
      env.audio
        ..playingRecitor = fakeReciters().first
        ..playingChapter = fakeSurahs()[35];
      await tester.pumpWidget(
        env.app(const ListeningFullPlayer(), locale: const Locale('ar')),
      );
      await settle(tester);
      // In RTL the slider fills from the right, so elapsed is on the right.
      final elapsed = tester.getCenter(find.text('0:00'));
      final remaining = tester.getCenter(find.text('−0:00'));
      expect(elapsed.dx, greaterThan(remaining.dx));
      // The bar tilted down to the right stays on the left: a "v".
      final bars = find.descendant(
        of: find.byKey(const Key('player_minimise')),
        matching: find.byType(Container),
      );
      expect(bars, findsNWidgets(2));
      expect(
        tester.getCenter(bars.at(0)).dx,
        lessThan(tester.getCenter(bars.at(1)).dx),
      );
    });

    testWidgets('heart toggles the favourite with a toast', (tester) async {
      final toasts = <String>[];
      debugListeningToast = toasts.add;
      addTearDown(() => debugListeningToast = null);
      await tester.pumpWidget(env.app(ReciterPage(group: group(1))));
      await settle(tester);
      await tester.tap(find.byKey(const Key('favourite_1')));
      await tester.pump();
      expect(env.favourites.favoriteReciterUuids, ['1']);
      expect(toasts, ['Mishary Alafasy added to favorites']);
    });
  });

  group('Reciters index', () {
    testWidgets('loose search finds Alafasy from "Afasi"', (tester) async {
      await tester.pumpWidget(env.app(const RecitersIndexScreen()));
      await settle(tester);
      expect(find.text('All reciters'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Afasi');
      await settle(tester);
      expect(find.byKey(const Key('reciter_row_1')), findsOneWidget);
      expect(find.byKey(const Key('reciter_row_3')), findsNothing);
      expect(find.text('1 reciter'), findsOneWidget);
    });

    testWidgets('Recent shelf fits two-line names at large text', (
      tester,
    ) async {
      await tester.runAsync(
        () => env.history.record(
          reciterId: 3,
          mainReciterId: 3,
          surahId: 36,
          position: const Duration(seconds: 40),
          duration: const Duration(minutes: 12),
          force: true,
        ),
      );
      for (final scale in [1.0, 1.3, 2.0]) {
        await tester.pumpWidget(
          env.app(
            Builder(
              builder:
                  (context) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: const RecitersIndexScreen(),
                  ),
            ),
          ),
        );
        await settle(tester);
        expect(find.text('Recent'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'text scale $scale');
      }
    });

    testWidgets('search bar ignores the host input theme', (tester) async {
      await tester.pumpWidget(
        env.app(
          Builder(
            builder:
                (context) => Theme(
                  data: Theme.of(context).copyWith(
                    inputDecorationTheme: const InputDecorationTheme(
                      filled: true,
                      fillColor: Colors.black,
                      contentPadding: EdgeInsets.all(20),
                      border: OutlineInputBorder(),
                      enabledBorder: OutlineInputBorder(),
                      focusedBorder: OutlineInputBorder(),
                    ),
                  ),
                  child: const RecitersIndexScreen(),
                ),
          ),
        ),
      );
      await settle(tester);
      final d =
          tester
              .widget<InputDecorator>(
                find.descendant(
                  of: find.byKey(const Key('reciters_search')),
                  matching: find.byType(InputDecorator),
                ),
              )
              .decoration;
      expect(d.filled, isFalse);
      expect(d.contentPadding, EdgeInsets.zero);
      expect(d.enabledBorder, InputBorder.none);
      expect(d.focusedBorder, InputBorder.none);
    });

    testWidgets('the count sits at the end of the section header', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(const RecitersIndexScreen()));
      await settle(tester);
      final width = tester.getSize(find.byType(RecitersIndexScreen)).width;
      final count = tester.getRect(find.text('3'));
      final title = tester.getRect(find.text('All reciters'));
      expect(count.right, moreOrLessEquals(width - 18, epsilon: 0.5));
      expect(count.bottom, moreOrLessEquals(title.bottom, epsilon: 3));
    });

    testWidgets('A–Z ignores a leading Al-', (tester) async {
      await tester.pumpWidget(env.app(const RecitersIndexScreen()));
      await settle(tester);
      final ys = [
        for (final id in [3, 1, 2])
          tester.getTopLeft(find.byKey(Key('reciter_row_$id'))).dy,
      ];
      // Abdul Rahman Al-Sudais, Mishary Alafasy, Partial Reciter.
      expect(ys, orderedEquals([...ys]..sort()));
    });

    testWidgets('favourites chip without favourites explains the heart', (
      tester,
    ) async {
      await tester.pumpWidget(env.app(const RecitersIndexScreen()));
      await settle(tester);
      await tester.tap(find.byKey(const Key('reciter_filter_favourites')));
      await settle(tester);
      expect(find.text('No favorite reciters yet'), findsOneWidget);
      await tester.tap(find.byKey(const Key('browse_all_reciters')));
      await settle(tester);
      expect(find.text('All reciters'), findsOneWidget);
    });
  });

  group('Downloads', () {
    testWidgets('empty state', (tester) async {
      await tester.pumpWidget(env.app(const DownloadsScreen()));
      await settle(tester);
      expect(find.text('Nothing downloaded yet'), findsOneWidget);
      expect(find.byKey(const Key('downloads_select')), findsNothing);
    });

    testWidgets('Delete bar clears the home indicator; full-size tick', (
      tester,
    ) async {
      // The host took the bottom inset for its (now hidden) navbar.
      tester.view.viewPadding = FakeViewPadding(
        bottom: 34 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewPadding);
      await tester.runAsync(() => saveDownload(1, 18));
      await tester.pumpWidget(
        env.app(
          Builder(
            builder:
                (context) => MediaQuery.removePadding(
                  context: context,
                  removeBottom: true,
                  child: const DownloadsScreen(),
                ),
          ),
        ),
      );
      await settle(tester);
      await tester.longPress(find.byKey(const Key('download_row_1:18')));
      await settle(tester);
      final screen = tester.getSize(find.byType(DownloadsScreen));
      final button = tester.getRect(find.byKey(const Key('downloads_delete')));
      expect(screen.height - button.bottom, moreOrLessEquals(14 + 34));
      final tick = find.descendant(
        of: find.byType(ListeningCheckCircle),
        matching: find.byType(Icon),
      );
      expect(tester.getSize(tick), const Size.square(24));
    });

    testWidgets('long-press selects and Delete asks to confirm', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await saveDownload(1, 18);
        await saveDownload(3, 36);
      });
      await tester.pumpWidget(env.app(const DownloadsScreen()));
      await settle(tester);
      expect(find.byKey(const Key('download_row_1:18')), findsOneWidget);
      expect(find.byKey(const Key('download_row_3:36')), findsOneWidget);

      await tester.longPress(find.byKey(const Key('download_row_1:18')));
      await settle(tester);
      expect(find.text('1 selected'), findsOneWidget);
      expect(listeningHidesNavbar.value, isTrue);

      await tester.tap(find.byKey(const Key('downloads_delete')));
      await settle(tester);
      expect(find.text('Delete 1 surah?'), findsOneWidget);
      expect(
        find.text(
          '1 surah will be removed from this phone. You can download it again anytime.',
        ),
        findsOneWidget,
      );
      // Cancel keeps everything; the deletion itself is covered by
      // listening_controller_test (real file IO).
      await tester.tap(find.byKey(const Key('listening_confirm_cancel')));
      await settle(tester);
      expect(find.text('Delete 1 surah?'), findsNothing);
      expect(find.byKey(const Key('download_row_1:18')), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);

      // Back leaves selection mode before leaving the screen.
      await tester.tap(find.byKey(const Key('downloads_cancel_select')));
      await settle(tester);
      expect(listeningHidesNavbar.value, isFalse);
    });

    testWidgets('Select all, then Deselect all', (tester) async {
      await tester.runAsync(() async {
        await saveDownload(1, 18);
        await saveDownload(3, 36);
      });
      await tester.pumpWidget(env.app(const DownloadsScreen()));
      await settle(tester);
      await tester.tap(find.byKey(const Key('downloads_select')));
      await settle(tester);
      expect(find.text('Select surahs'), findsOneWidget);
      await tester.tap(find.byKey(const Key('downloads_select_all')));
      await settle(tester);
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Deselect all'), findsOneWidget);
      await tester.tap(find.byKey(const Key('downloads_cancel_select')));
      await settle(tester);
      expect(find.text('Downloads'), findsOneWidget);
    });

    testWidgets('Delete shows only with a selection; all of it is Delete all', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await saveDownload(1, 18);
        await saveDownload(3, 36);
      });
      await tester.pumpWidget(env.app(const DownloadsScreen()));
      await settle(tester);
      final delete = find.byKey(const Key('downloads_delete'));
      String label() =>
          tester
              .widget<ListeningPrimaryButton>(
                find.byKey(const Key('downloads_delete')),
              )
              .label;

      await tester.tap(find.byKey(const Key('downloads_select')));
      await settle(tester);
      expect(delete, findsNothing);

      await tester.tap(find.byKey(const Key('download_row_1:18')));
      await settle(tester);
      expect(label(), isNot('Delete all'));

      await tester.tap(find.byKey(const Key('download_row_3:36')));
      await settle(tester);
      expect(label(), 'Delete all');

      await tester.tap(find.byKey(const Key('downloads_select_all')));
      await settle(tester);
      expect(find.text('Select surahs'), findsOneWidget);
      expect(delete, findsNothing);
    });
  });

  testWidgets('Listening page shows home and pushes inside its navigator', (
    tester,
  ) async {
    await tester.pumpWidget(env.app(const QuranListeningPage()));
    await settle(tester);
    expect(find.byType(ListeningHome), findsOneWidget);
    await tester.tap(find.byKey(const Key('listening_home_search')));
    await settle(tester);
    expect(find.byType(RecitersIndexScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('listening_screen_back')));
    await settle(tester);
    expect(find.byType(RecitersIndexScreen), findsNothing);
    expect(find.byType(ListeningHome), findsOneWidget);
  });
}

class _BulkRunning extends DownloadController {
  _BulkRunning() : super(reciterId: '');

  @override
  BulkDownloadStatus? bulkDownloadStatus(String reciterId) =>
      BulkDownloadStatus(
        reciterId: reciterId,
        totalSurahs: 114,
        downloadedCount: 1,
      );
}
