import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_artwork.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Starting a surah selects only that one: while its queue loads, the player
/// still reports a place in the last queue, and then the first of the new one.
void main() {
  late ListeningTestEnv env;
  final reciter = Reciter(
    id: 1,
    mainReciterId: 1,
    reciterName: 'R',
    serverUrl: 'https://cdn.example/',
    mushaf: const [],
    surahsList: const ['1', '2', '3', '4', '5', '6'],
  );
  final surahs = fakeSurahs().take(6).toList();
  const baqarah = 1, maidah = 4;

  setUp(() async {
    JustAudioPlatform.instance = FakeAudioPlatform();
    ReciterArtwork.reset();
    ReciterArtwork.loadPhoto = (_) async => File('photo.jpg');
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() async {
    ReciterArtwork.reset();
    await env.tearDown();
  });

  Future<BuildContext> pumpContext(WidgetTester tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      env.app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return context;
  }

  Future<bool> tap(BuildContext context, int index) => startListening(
    context,
    tracks: [for (final s in surahs) ListeningTrack(reciter, s)],
    startIndex: index,
  );

  Future<void> loaded() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  for (final close in [true, false]) {
    testWidgets('only the tapped surah is selected (mini player '
        '${close ? 'closed' : 'open'})', (tester) async {
      final context = await pumpContext(tester);
      final audio = env.audio;
      final selected = <int?>[];
      await tester.runAsync(() async {
        await tap(context, baqarah);
        await loaded();
        expect(audio.playingChapter!.id, surahs[baqarah].id);
        if (close) {
          await audio.disposePlayer();
          await loaded();
        }

        void note() {
          if (audio.playingRecitor != null) {
            selected.add(audio.playingChapterId);
          }
        }

        audio.addListener(note);
        await tap(context, maidah);
        await loaded();
        audio.removeListener(note);
      });
      expect(selected.toSet(), {surahs[maidah].id});

      // Next still moves the selection.
      await tester.runAsync(() async {
        await audio.audioPlayer.seek(Duration.zero, index: maidah + 1);
        (JustAudioPlatform.instance as FakeAudioPlatform).player.emit();
        await loaded();
      });
      expect(audio.playingChapter!.id, surahs[maidah + 1].id);
      await tester.runAsync(() => audio.disposePlayer(notify: false));
    });
  }

  testWidgets('closing the player while a surah loads keeps it closed', (
    tester,
  ) async {
    final context = await pumpContext(tester);
    await tester.runAsync(() async {
      await tap(context, baqarah);
      await env.audio.disposePlayer();
      await loaded();
    });
    expect(env.audio.playingRecitor, isNull);
  });
}
