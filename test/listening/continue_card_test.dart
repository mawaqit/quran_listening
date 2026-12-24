import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_artwork.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/common.dart'
    show debugListeningToast;

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Continue listening shows the last surah played, online and offline; what
/// plays now takes its place.
void main() {
  late ListeningTestEnv env;
  late FakeAudioPlatform platform;
  final toasts = <String>[];
  final card = find.byKey(const Key('listening_continue_card'));

  setUp(() async {
    toasts.clear();
    debugListeningToast = toasts.add;
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    ReciterArtwork.reset();
    ReciterArtwork.loadPhoto = (_) async => File('photo.jpg');
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() async {
    debugListeningToast = null;
    ReciterArtwork.reset();
    await env.tearDown();
  });

  Future<void> listened(
    int reciterId,
    int surahId, {
    Duration position = const Duration(minutes: 3),
  }) => env.history.record(
    reciterId: reciterId,
    mainReciterId: reciterId,
    surahId: surahId,
    position: position,
    duration: const Duration(minutes: 10),
    force: true,
  );

  /// Al-Fatihah is saved and was played before; Ya-Sin, not saved, was last.
  Future<void> pumpHome(
    WidgetTester tester, {
    Duration lastPosition = const Duration(minutes: 3),
    Locale locale = const Locale('en'),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 1400);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final file = File('${env.dir.path}/1-1.mp3')..writeAsStringSync('x');
      await ReciterHiveManager().recitationsBox.put(
        DownloadedRecitationPath,
        json.encode({
          '1': {'1': file.path},
        }),
      );
      await env.downloads.loadDownloadedRecitations();
      await listened(1, 1);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await listened(3, 36, position: lastPosition);
    });
    await tester.pumpWidget(env.app(const ListeningHome(), locale: locale));
    await settle(tester);
  }

  Future<void> goOffline(WidgetTester tester) async {
    env.controller.connectivity.reportFailure();
    await settle(tester);
  }

  Future<void> goOnline(WidgetTester tester) async {
    env.controller.connectivity.reportSuccess();
    await settle(tester);
  }

  void expectCard(String surah, String label) {
    expect(find.descendant(of: card, matching: find.text(surah)), findsOne);
    expect(find.descendant(of: card, matching: find.text(label)), findsOne);
  }

  double opacity(WidgetTester tester) =>
      tester
          .widget<Opacity>(
            find.ancestor(of: card, matching: find.byType(Opacity)).first,
          )
          .opacity;

  testWidgets('offline it keeps the last surah played, greyed out', (
    tester,
  ) async {
    await pumpHome(tester);
    expectCard('Ya-Sin', 'Continue listening');
    expect(opacity(tester), 1);

    await goOffline(tester);
    expectCard('Ya-Sin', 'Continue listening');
    expect(opacity(tester), lessThan(1));
    await tester.tap(card);
    await settle(tester);
    expect(toasts, hasLength(1));
    expect(platform.loads, isEmpty);

    await goOnline(tester);
    expectCard('Ya-Sin', 'Continue listening');
    expect(opacity(tester), 1);
  });

  testWidgets('a downloaded surah played offline becomes the last played', (
    tester,
  ) async {
    await pumpHome(tester);
    await goOffline(tester);
    // On the real clock, so the history it saves gets written.
    await tester.runAsync(() async {
      env.controller.attach(env.audio);
      await tester.tap(find.byKey(const Key('downloaded_card_1_1')));
      await Future<void>.delayed(const Duration(milliseconds: 500));
      platform.player.emit(position: const Duration(seconds: 20));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    expectCard('Al-Fatihah', 'Now playing');
    expect(opacity(tester), 1);

    // The player is closed: still that one, offline and back online.
    await tester.runAsync(() async {
      await env.audio.disposePlayer();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await settle(tester);
    expectCard('Al-Fatihah', 'Continue listening');
    expect(opacity(tester), 1);
    await goOnline(tester);
    expectCard('Al-Fatihah', 'Continue listening');
    // As after the app is opened again: read from the device.
    expect(ListeningHistory(env.historyBox).latest?.surahId, 1);
  });

  testWidgets('a surah heard to its end gives way to the unfinished one', (
    tester,
  ) async {
    await pumpHome(tester, lastPosition: const Duration(minutes: 10));
    expectCard('Al-Fatihah', 'Continue listening');
    await goOffline(tester);
    expectCard('Al-Fatihah', 'Continue listening');
  });

  final glyph = find.descendant(of: card, matching: find.byType(SurahGlyph));

  testWidgets('the calligraphy is larger and stays inside the card', (
    tester,
  ) async {
    await pumpHome(tester);
    expectCard('Ya-Sin', 'Continue listening');
    expect(tester.widget<SurahGlyph>(glyph).size, 40);
    expect(
      tester.getRect(glyph).right,
      lessThanOrEqualTo(tester.getRect(card).right - 16),
    );
  });

  testWidgets('in Arabic the name shows once, in calligraphy', (tester) async {
    await pumpHome(tester, locale: const Locale('ar'));
    expect(
      find.descendant(of: card, matching: find.text('Ya-Sin')),
      findsNothing,
    );
    expect(glyph, findsOneWidget);
    // Where the name was: at the start, under the label.
    final cardBox = tester.getRect(card);
    final glyphBox = tester.getRect(glyph);
    expect(cardBox.right - glyphBox.right, 16);
    final label = tester.getRect(
      find.descendant(of: card, matching: find.byType(Text)).first,
    );
    expect(glyphBox.top, greaterThanOrEqualTo(label.bottom));
    // The screen reader still says it.
    expect(find.bySemanticsLabel(RegExp('Ya-Sin')), findsWidgets);
  });
}
