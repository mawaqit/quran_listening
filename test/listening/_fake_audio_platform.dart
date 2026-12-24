import 'dart:async';

import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';

/// A just_audio platform that plays nothing: it records what is loaded and
/// lets a test send the player's events.
class PlatformLoad {
  PlatformLoad(this.request);
  final LoadRequest request;

  List<String> get uris {
    final out = <String>[];
    void walk(AudioSourceMessage m) {
      if (m is ConcatenatingAudioSourceMessage) {
        m.children.forEach(walk);
      } else if (m is UriAudioSourceMessage) {
        out.add(m.uri);
      }
    }

    walk(request.audioSourceMessage);
    return out;
  }
}

class FakeAudioPlatform extends JustAudioPlatform {
  /// What every player loaded, in order: just_audio may start a new platform
  /// player for a reload.
  final loads = <PlatformLoad>[];
  late FakePlatformPlayer player;

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async =>
      player = FakePlatformPlayer(request.id, loads);

  @override
  Future<DisposePlayerResponse> disposePlayer(
    DisposePlayerRequest request,
  ) async => DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
    DisposeAllPlayersRequest request,
  ) async => DisposeAllPlayersResponse();
}

class FakePlatformPlayer extends AudioPlayerPlatform {
  FakePlatformPlayer(super.id, this.loads);

  final _events = StreamController<PlaybackEventMessage>.broadcast();
  final List<PlatformLoad> loads;
  int _index = 0;

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Stream<PlayerDataMessage> get playerDataMessageStream => const Stream.empty();

  void emit({
    Duration position = Duration.zero,
    Duration? buffered,
    bool error = false,
    ProcessingStateMessage state = ProcessingStateMessage.ready,
  }) => _events.add(
    PlaybackEventMessage(
      processingState: error ? ProcessingStateMessage.idle : state,
      updateTime: DateTime.now(),
      updatePosition: position,
      bufferedPosition: buffered ?? position,
      duration: const Duration(minutes: 10),
      icyMetadata: null,
      currentIndex: _index,
      androidAudioSessionId: null,
      errorCode: error ? 0 : null,
      errorMessage: error ? 'Source error' : null,
    ),
  );

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    if (PlatformLoad(request).uris.isNotEmpty) loads.add(PlatformLoad(request));
    _index = request.initialIndex ?? 0;
    emit(position: request.initialPosition ?? Duration.zero);
    return LoadResponse(duration: const Duration(minutes: 10));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();
  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

  /// Like ExoPlayer when its source fails: a seek never answers.
  bool seekHangs = false;
  final seeks = <SeekRequest>[];
  Completer<SeekResponse>? _hangingSeek;

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    seeks.add(request);
    if (seekHangs) return (_hangingSeek = Completer<SeekResponse>()).future;
    _index = request.index ?? _index;
    return SeekResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
    SetSkipSilenceRequest request,
  ) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(
    SetShuffleModeRequest request,
  ) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
    SetShuffleOrderRequest request,
  ) async => SetShuffleOrderResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
    SetAndroidAudioAttributesRequest request,
  ) async => SetAndroidAudioAttributesResponse();
  @override
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
  setAutomaticallyWaitsToMinimizeStalling(
    SetAutomaticallyWaitsToMinimizeStallingRequest request,
  ) async => SetAutomaticallyWaitsToMinimizeStallingResponse();
  @override
  Future<SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse>
  setCanUseNetworkResourcesForLiveStreamingWhilePaused(
    SetCanUseNetworkResourcesForLiveStreamingWhilePausedRequest request,
  ) async => SetCanUseNetworkResourcesForLiveStreamingWhilePausedResponse();
  @override
  Future<SetPreferredPeakBitRateResponse> setPreferredPeakBitRate(
    SetPreferredPeakBitRateRequest request,
  ) async => SetPreferredPeakBitRateResponse();
  @override
  Future<SetAllowsExternalPlaybackResponse> setAllowsExternalPlayback(
    SetAllowsExternalPlaybackRequest request,
  ) async => SetAllowsExternalPlaybackResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    // Lets the test end.
    _hangingSeek?.complete(SeekResponse());
    _hangingSeek = null;
    return DisposeResponse();
  }
}
