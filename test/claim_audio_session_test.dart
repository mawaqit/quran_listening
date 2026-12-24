import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/src/providers/audio_provider.dart';

/// The host app gives up its own players (Azkar, Duas, the mushaf) in
/// [AudioPlayerProvider.onClaimAudioSession]: `just_audio_background` allows a
/// single platform player, and a paused one still holds it. Every way of
/// starting Quran playback must call the hook and wait for it before playing.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AudioPlayerProvider provider;
  late List<String> events;
  late Completer<void> claimDone;

  setUp(() {
    provider = AudioPlayerProvider();
    events = [];
    claimDone = Completer<void>();
    AudioPlayerProvider.onClaimAudioSession = () async {
      events.add('claim started, playing=${provider.audioPlayer.playing}');
      await claimDone.future;
      events.add('claim done');
    };
  });

  tearDown(() {
    AudioPlayerProvider.onClaimAudioSession = null;
  });

  Future<void> expectClaimedBeforePlaying(Future<void> Function() start) async {
    // play() completes only when playback stops: don't wait for it.
    unawaited(start());
    await pumpEventQueue();
    expect(events, ['claim started, playing=false']);
    expect(
      provider.audioPlayer.playing,
      isFalse,
      reason: 'must not play while the other player still holds the slot',
    );

    claimDone.complete();
    await pumpEventQueue();
    expect(events.last, 'claim done');
    expect(provider.audioPlayer.playing, isTrue);
  }

  test('play() claims the audio session first', () async {
    await expectClaimedBeforePlaying(provider.play);
  });

  test('resume() claims the audio session first', () async {
    await expectClaimedBeforePlaying(provider.resume);
  });

  test('playIndex() claims the audio session first', () async {
    await expectClaimedBeforePlaying(() => provider.playIndex(index: 0));
  });

  test('playIndex() without an index does nothing', () async {
    await provider.playIndex();
    expect(events, isEmpty);
  });
}
