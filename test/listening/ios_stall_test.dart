import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Offline, iOS reports no error when a stream has no sound left: it still
/// says it plays, and its position goes on past what is downloaded (or it
/// stays buffering). The player must wait for the connection at that spot.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioPlatform platform;
  late AudioPlayerProvider audio;
  late bool online;
  final surahs = fakeSurahs().take(2).toList();
  const buffered = Duration(minutes: 2);
  const spot = Duration(minutes: 5);

  Future<void> start({
    TargetPlatform on = TargetPlatform.iOS,
    String scheme = 'https',
  }) async {
    debugDefaultTargetPlatformOverride = on;
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    online = false;
    audio = AudioPlayerProvider(checkInternet: () async => online)
      ..subscribeToStreams();
    unawaited(
      audio.setPlaylist(
        [
          for (final s in surahs)
            AudioSource.uri(Uri.parse('$scheme://cdn.example/${s.id}.mp3')),
        ],
        surahs,
        [fakeReciters().first],
        PlayerType.reciterUnLikedSurahs,
      ),
    );
    // setPlaylist waits before it loads, longer on a busy machine.
    for (var i = 0; i < 100 && platform.loads.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    platform.player.emit(
      position: const Duration(minutes: 1),
      buffered: buffered,
    );
    await pumpEventQueue();
  }

  tearDown(() async {
    await audio.disposePlayer(notify: false);
    audio.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> wait(double seconds) =>
      Future<void>.delayed(Duration(milliseconds: (seconds * 1000).round()));

  /// Drags to [spot], which is not downloaded.
  Future<void> dragOffline() async {
    await audio.seekTo(spot);
    platform.player.emit(position: spot, buffered: buffered);
    await wait(2.5);
  }

  test('a drag past what is downloaded waits at that spot', () async {
    await start();
    await dragOffline();
    expect(audio.waitingForNetwork.value, isTrue);
    expect(audio.heldPosition, spot);
    expect(audio.audioPlayer.playing, isTrue);
  });

  test('running out of sound waits too', () async {
    await start();
    platform.player.emit(
      position: buffered,
      buffered: buffered,
      state: ProcessingStateMessage.buffering,
    );
    await wait(2.5);
    expect(audio.waitingForNetwork.value, isTrue);
    expect(audio.heldPosition, buffered);
  });

  test('the silent player is kept from running to the end', () async {
    await start();
    await dragOffline();
    platform.player.seeks.clear();
    await wait(4);
    expect(platform.player.seeks, isNotEmpty);
    expect(platform.player.seeks.last.position, spot);
    expect(audio.waitingForNetwork.value, isTrue);
  });

  test('back online it goes on from that spot, without a reload', () async {
    await start();
    await dragOffline();
    platform.player.emit(
      position: spot + const Duration(seconds: 2, milliseconds: 500),
      buffered: buffered,
    );
    online = true;
    await wait(3.5);
    expect(audio.waitingForNetwork.value, isFalse);
    expect(platform.player.seeks.last.position, spot);
    expect(platform.loads, hasLength(1));
  });

  test('a drag while waiting moves the spot', () async {
    await start();
    await dragOffline();
    const other = Duration(minutes: 7);
    await audio.seekTo(other);
    platform.player.emit(position: other, buffered: buffered);
    await wait(1);
    expect(audio.waitingForNetwork.value, isTrue);
    expect(audio.heldPosition, other);
  });

  test('a drag back to a downloaded part plays it offline', () async {
    await start();
    await dragOffline();
    const back = Duration(seconds: 30);
    await audio.seekTo(back);
    platform.player.emit(position: back, buffered: buffered);
    await wait(2);
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.heldPosition, isNull);
  });

  test('another surah does not keep the old spot', () async {
    await start();
    await dragOffline();
    await audio.audioPlayer.seek(Duration.zero, index: 1);
    platform.player.emit(buffered: buffered);
    await wait(0.3);
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.heldPosition, isNull);
  });

  test('a saved file takes over instead of waiting', () async {
    await start();
    audio.savedFileFor = (_, id) => '/files/$id.mp3';
    await dragOffline();
    expect(audio.waitingForNetwork.value, isFalse);
    expect(platform.loads, hasLength(2));
    expect(platform.loads.last.request.initialPosition, spot);
  });

  test('an error while waiting still reloads back online', () async {
    await start();
    await dragOffline();
    platform.player.emit(error: true);
    online = true;
    await wait(3.5);
    expect(audio.waitingForNetwork.value, isFalse);
    expect(platform.loads, hasLength(2));
    expect(platform.loads.last.request.initialPosition, spot);
  });

  test('online it only holds the timer until the sound comes', () async {
    await start();
    online = true;
    await dragOffline();
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.heldPosition, spot);
    platform.player.emit(
      position: spot,
      buffered: spot + const Duration(minutes: 1),
    );
    await wait(0.6);
    expect(audio.heldPosition, isNull);
  });

  test('saved files and Android are left alone', () async {
    await start(scheme: 'file');
    await dragOffline();
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.heldPosition, isNull);
    await audio.disposePlayer(notify: false);
    audio.dispose();

    await start(on: TargetPlatform.android);
    await dragOffline();
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.heldPosition, isNull);
  });
}
