import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Surahs deleted from Downloads while they are in the queue: their files are
/// gone, so when one comes up it must stream, not leave the player stuck.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioPlatform platform;
  late AudioPlayerProvider audio;
  late bool online;
  final surahs = fakeSurahs().take(3).toList();
  final saved = <int, String>{};
  String url(int id) => 'https://cdn.example/$id.mp3';

  setUp(() async {
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    online = true;
    saved
      ..clear()
      ..addAll({for (final s in surahs) s.id: '/files/${s.id}.mp3'});
    audio =
        AudioPlayerProvider(checkInternet: () async => online)
          ..savedFileFor = ((_, id) => saved[id])
          ..streamUrlFor = ((_, id) => url(id))
          ..subscribeToStreams();
    unawaited(
      audio.setPlaylist(
        [for (final s in surahs) AudioSource.file(saved[s.id]!)],
        surahs,
        [for (final _ in surahs) fakeReciters().first],
        PlayerType.allSavedSurahs,
      ),
    );
    // setPlaylist waits before it loads, longer on a busy machine.
    for (var i = 0; i < 100 && platform.loads.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    // Al-Falaq plays; it and the next one are deleted.
    platform.player.emit(position: const Duration(seconds: 40));
    await pumpEventQueue();
    saved
      ..remove(surahs[0].id)
      ..remove(surahs[1].id);
  });

  tearDown(() async {
    await audio.disposePlayer(notify: false);
    audio.dispose();
  });

  /// Next: the player moves on, then fails to open the file.
  Future<void> next() async {
    await audio.seekToNextSafe();
    platform.player.emit();
    await pumpEventQueue();
    platform.player.emit(error: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  test('online, Next streams the deleted surah from its start', () async {
    await next();
    final load = platform.loads.last;
    expect(platform.loads, hasLength(2));
    // The deleted ones stream, the saved one keeps its file.
    expect(load.uris, [
      url(surahs[0].id),
      url(surahs[1].id),
      'file:///files/${surahs[2].id}.mp3',
    ]);
    expect(load.request.initialIndex, 1);
    expect(load.request.initialPosition!.inSeconds, 0);
    expect(audio.playingChapter!.id, surahs[1].id);
    expect(audio.audioPlayer.playing, isTrue);
    expect(audio.waitingForNetwork.value, isFalse);
  });

  test('offline, Next waits, and streams once online', () async {
    online = false;
    await next();
    expect(platform.loads, hasLength(1));
    expect(audio.waitingForNetwork.value, isTrue);

    online = true;
    await Future<void>.delayed(const Duration(milliseconds: 3300));
    expect(audio.waitingForNetwork.value, isFalse);
    expect(platform.loads.last.uris[1], url(surahs[1].id));
    expect(platform.loads.last.request.initialIndex, 1);
    expect(platform.loads.last.request.initialPosition!.inSeconds, 0);
  });

  test('a drag in the deleted surah goes on streaming at that spot', () async {
    platform.player.emit(position: const Duration(minutes: 4));
    await pumpEventQueue();
    platform.player.emit(position: const Duration(minutes: 4), error: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final load = platform.loads.last;
    expect(load.uris.first, url(surahs[0].id));
    expect(load.request.initialIndex, 0);
    expect(load.request.initialPosition!.inSeconds, 240);
  });

  test('a saved surah plays on when the next one was deleted', () async {
    // Android can report the next surah's missing file on the current one.
    online = false;
    saved[surahs[0].id] = '/files/${surahs[0].id}.mp3';
    platform.player.emit(position: const Duration(minutes: 4), error: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final load = platform.loads.last;
    expect(load.uris.first, 'file:///files/${surahs[0].id}.mp3');
    expect(load.uris[1], url(surahs[1].id));
    expect(audio.waitingForNetwork.value, isFalse);
  });

  test('a stream that fails online is not loaded again and again', () async {
    await next();
    platform.player.emit(error: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(platform.loads, hasLength(2));
  });
}
