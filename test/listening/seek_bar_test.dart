import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Dragging the seek bar offline past what is buffered makes the stream fail,
/// and then Android never answers the seek. The bar must still let go of the
/// dragged spot and follow the player.
void main() {
  late ListeningTestEnv env;
  late FakeAudioPlatform platform;

  setUp(() async {
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    env = ListeningTestEnv();
    await env.setUp();
    // The reciter's photo cache asks for a temporary folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => env.dir.path,
        );
  });

  tearDown(() => env.tearDown());

  testWidgets('the seek bar follows the player when a seek never ends', (
    tester,
  ) async {
    env.audio
      ..playingRecitor = fakeReciters().first
      ..playingChapter = fakeSurahs()[35];
    // On the real clock, so the history it saves gets written.
    await tester.runAsync(() async {
      env.controller.attach(env.audio);
      await env.audio.audioPlayer.setAudioSource(
        AudioSource.uri(Uri.parse('https://cdn.example/36.mp3')),
      );
    });
    await tester.pumpWidget(env.app(const ListeningFullPlayer()));
    await settle(tester);
    expect(find.text('0:00'), findsOneWidget);

    platform.player.seekHangs = true;
    // The fake surah is 10 minutes: drag to the end.
    final seek = find.byKey(const Key('player_seek'));
    await tester.drag(seek, Offset(tester.getSize(seek).width, 0));
    await settle(tester);

    // The file takes over and the player reports where it plays.
    await tester.runAsync(() async {
      platform.player.emit(position: const Duration(minutes: 3, seconds: 8));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle(tester);
    expect(find.text('3:08'), findsOneWidget);

    await tester.runAsync(() => env.audio.disposePlayer(notify: false));
  });

  testWidgets('iOS: a drag offline stops the timer and shows the wait', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    env.audio.dispose();
    final audio =
        env.audio = AudioPlayerProvider(checkInternet: () async => false);
    await tester.runAsync(() async {
      audio
        ..reciters = [fakeReciters().first]
        ..chapters = [fakeSurahs()[35]]
        ..subscribeToStreams();
      env.controller.attach(audio);
      await audio.audioPlayer.setAudioSource(
        AudioSource.uri(Uri.parse('https://cdn.example/36.mp3')),
      );
      unawaited(audio.audioPlayer.play());
      await audio.seekTo(const Duration(minutes: 5));
      platform.player.emit(
        position: const Duration(minutes: 5),
        buffered: const Duration(minutes: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 2500));
    });
    await tester.pumpWidget(env.app(const ListeningFullPlayer()));
    await settle(tester);
    // The player itself runs on without sound.
    expect(audio.audioPlayer.position, greaterThan(const Duration(minutes: 5)));
    expect(env.controller.position.value, const Duration(minutes: 5));
    expect(find.text('5:00'), findsOneWidget);
    expect(find.textContaining('Waiting for connection'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
    await tester.runAsync(() => audio.disposePlayer(notify: false));
  });
}
