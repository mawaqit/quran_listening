import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/src/providers/audio_provider.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// A surah downloaded while it streams keeps streaming from its buffer.
/// Offline, the stream fails mid-surah: the player must go on from the saved
/// file at the same spot, not wait for the network.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioPlatform platform;
  late AudioPlayerProvider audio;
  final reciter = fakeReciters().first;
  final surahs = fakeSurahs().take(2).toList();
  final saved = <int, String>{};

  setUp(() async {
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    saved.clear();
    audio =
        AudioPlayerProvider()..savedFileFor = ((r, surahId) => saved[surahId]);
    audio.subscribeToStreams();
    unawaited(
      audio.setPlaylist(
        [
          for (final s in surahs)
            AudioSource.uri(Uri.parse('https://cdn.example/${s.id}.mp3')),
        ],
        surahs,
        [for (final _ in surahs) reciter],
        PlayerType.reciterUnLikedSurahs,
      ),
    );
    // setPlaylist waits before it loads, longer on a busy machine.
    for (var i = 0; i < 100 && platform.loads.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(platform.loads, hasLength(1));
  });

  tearDown(() async {
    await audio.disposePlayer(notify: false);
  });

  Future<void> streamFailsAt(Duration position) async {
    platform.player.emit(position: position);
    await pumpEventQueue();
    platform.player.emit(position: position, error: true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  test('a stream that fails goes on from the file saved since', () async {
    saved[surahs.first.id] = '/files/first.mp3';
    await streamFailsAt(const Duration(minutes: 2, seconds: 17));

    final load = platform.loads.last;
    expect(platform.loads, hasLength(2));
    expect(load.uris, [
      'file:///files/first.mp3',
      'https://cdn.example/${surahs[1].id}.mp3',
    ]);
    expect(load.request.initialIndex, 0);
    expect(load.request.initialPosition!.inSeconds, 137);
    expect(audio.waitingForNetwork.value, isFalse);
  });

  test('without a saved file it waits for the network', () async {
    await streamFailsAt(const Duration(minutes: 1));
    expect(platform.loads, hasLength(1));
    expect(audio.waitingForNetwork.value, isTrue);
  });

  test('playing a stuck surah again uses the file saved since', () async {
    await streamFailsAt(const Duration(minutes: 1));
    expect(audio.waitingForNetwork.value, isTrue);

    saved[surahs.first.id] = '/files/first.mp3';
    unawaited(audio.play());
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final load = platform.loads.last;
    expect(load.uris.first, 'file:///files/first.mp3');
    // Playing moves the position on by a few microseconds.
    expect(load.request.initialPosition!.inSeconds, 60);
    expect(audio.waitingForNetwork.value, isFalse);
    expect(audio.audioPlayer.playing, isTrue);
  });
}
