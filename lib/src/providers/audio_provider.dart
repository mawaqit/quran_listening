import 'dart:async';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mawaqit_core_logger/mawaqit_core_logger.dart';
import 'package:provider/provider.dart';

import '../models/reciter.dart';
import '../utils/helpers/connectivity.dart';
import '../models/surah_model.dart';
import 'reciters_controller.dart';

enum PlayerType {
  allSavedSurahs,
  reciterLikedSurahs,
  reciterUnLikedSurahs,
  reciterSavedSurahs,
}

class AudioPlayerProvider extends ChangeNotifier {
  /// Lets the host app release its own player before this one takes the
  /// single audio session `just_audio_background` allows.
  static Future<void> Function()? onClaimAudioSession;

  AudioPlayerProvider({Future<bool> Function()? checkInternet})
    : _checkInternet = checkInternet ?? checkInternetConnection;

  final Future<bool> Function() _checkInternet;

  final AudioPlayer _audioPlayer = AudioPlayer();

  // stream subs
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<LoopMode>? _loopModeSub;
  StreamSubscription<bool>? _shuffleSub;
  StreamSubscription<PlayerException>? _errorSub;

  /// True while a stream failed because the device went offline; playback
  /// resumes from where it stopped once the connection is back.
  final ValueNotifier<bool> waitingForNetwork = ValueNotifier(false);
  Timer? _reconnectTimer;
  bool _isCheckingConnection = false;
  int? _resumeIndex;
  Duration _resumePosition = Duration.zero;

  /// When a stream runs out of buffer offline, ExoPlayer rewinds to zero a few
  /// seconds before it reports the error, so keep where playback really was.
  Duration _positionBeforeRewind = Duration.zero;
  DateTime? _rewoundAt;

  /// Offline, iOS reports no error when a stream has no sound left: it still
  /// says it plays, and its position goes on past what is downloaded. So on
  /// iOS this looks for that itself; other platforms report the error.
  Timer? _stallTimer;
  static const _stallCheckEvery = Duration(milliseconds: 500);

  /// Where the sound ran out, and since when; null while there is sound.
  Duration? _stalledAt;
  DateTime? _stalledSince;
  DateTime? _soundSince;
  bool _isCheckingStall = false;

  /// Whether [waitingForNetwork] comes from a stall, not from an error.
  bool _waitingAfterStall = false;
  Duration? _seekTarget;
  int? _playingIndex;

  /// Whether the player's place in the queue is not the surah to show: once
  /// it is closed, it still reports the last surah, and while [setPlaylist]
  /// loads, the first of the new queue.
  bool _ignoresIndex = false;
  int _playlistLoads = 0;

  OverlayEntry? floatingPlayer;
  PlayerType? playerType;

  List<Reciter> reciters = [];
  Reciter? reciter;
  Reciter? playingRecitor;
  int? currentReciterId;
  List<SurahModel> chapters = [];

  /// The saved file of [surahId] in [reciter]'s recitation, or null. Set by
  /// whoever starts playback, so a stream that fails can switch to a file
  /// saved since the queue was built.
  String? Function(Reciter reciter, int surahId)? savedFileFor;

  /// The address [surahId] in [reciter]'s recitation streams from, or null.
  /// Set with [savedFileFor], so a surah deleted from the device since the
  /// queue was built can stream instead.
  String? Function(Reciter reciter, int surahId)? streamUrlFor;

  SurahModel? playingChapter;
  int? playingChapterIndex;
  int? playingChapterId;

  bool _isPlaying = false;
  bool _isFloating = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isShuffled = false;
  LoopMode _loopMode = LoopMode.off;
  bool _isLooping = false;
  double _playbackSpeed = 1.0;

  /// Supported speed steps for the UI.
  static const List<double> speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5];

  // to avoid spam from position
  Duration _lastNotifiedPosition = Duration.zero;

  // ===== getters =====
  AudioPlayer get audioPlayer => _audioPlayer;
  bool get isPlaying => _isPlaying;
  bool get isFloating => _isFloating;
  Duration get duration => _duration;
  Duration get position => _position;
  bool get isLooping => _isLooping;
  double get playbackSpeed => _playbackSpeed;

  SurahModel? get nextChapter =>
      playingChapterIndex != null && playingChapterIndex! + 1 < chapters.length
          ? chapters[playingChapterIndex! + 1]
          : null;

  Reciter? get currentReciterDetail {
    if (reciters.isEmpty) return null;
    if (playingChapterIndex != null &&
        playingChapterIndex! >= 0 &&
        playingChapterIndex! < reciters.length &&
        reciters.length != 1) {
      return reciters[playingChapterIndex!];
    }
    return reciters.first;
  }

  void showHideFloatingPlayer(
    bool value, {
    BuildContext? context,
    bool notify = true,
  }) {
    if (value == _isFloating) return;
    _isFloating = value;
    if (notify) notifyListeners();
  }

  set position(Duration value) {
    _position = value;
    notifyListeners();
  }

  set loopMode(LoopMode value) {
    _loopMode = value;
    _audioPlayer.setLoopMode(_loopMode);
    notifyListeners();
  }

  set isLooping(bool value) {
    _isLooping = value;
    _audioPlayer.setLoopMode(value ? LoopMode.one : LoopMode.off);
    notifyListeners();
  }

  set playbackSpeed(double value) {
    _playbackSpeed = value;
    _audioPlayer.setSpeed(value);
    notifyListeners();
  }

  /// Cycles to the next speed step, wrapping back to the first.
  void cyclePlaybackSpeed() {
    final currentIndex = speedSteps.indexOf(_playbackSpeed);
    final nextIndex = (currentIndex + 1) % speedSteps.length;
    playbackSpeed = speedSteps[nextIndex];
  }

  changeReciter(Reciter newReciter) {
    reciter = newReciter;
    currentReciterId = newReciter.id;
    notifyListeners();
  }

  void setPlayingRecitor(Reciter recitor) {
    playingRecitor = recitor;
    notifyListeners();
  }

  getCurrentReciter({required BuildContext context}) {
    final recitersController = Provider.of<RecitorsProvider>(
      context,
      listen: false,
    );
    reciter =
        recitersController.reciters.isNotEmpty
            ? recitersController.reciters.firstWhere(
              (element) => element.id == currentReciterId,
            )
            : null;
    return reciter;
  }

  getCurrentReciterV3({required BuildContext context}) {
    reciter = context.read<RecitorsProvider>().reciters.firstWhereOrNull(
      (element) => element.id == currentReciterId,
    );
    return reciter;
  }

  Future<void> setPlaylist(
    List<AudioSource> playlist,
    List<SurahModel> chaptersList,
    List<Reciter> reciter1,
    PlayerType playerType1, {
    int? index,
  }) async {
    playerType = playerType1;
    chapters = chaptersList;
    reciters = reciter1;
    playingChapterIndex = index ?? 0;
    playingChapter = chapters[playingChapterIndex!];
    playingChapterId = playingChapter!.id;

    // Immediately set playingRecitor for single reciter playlists (Liked/All Recitators tabs)
    if (reciters.isNotEmpty) {
      if (reciters.length == 1) {
        // Single reciter playlist - set immediately
        playingRecitor = reciters.first;
      } else if (playingChapterIndex != null &&
          playingChapterIndex! >= 0 &&
          playingChapterIndex! < reciters.length) {
        // Multiple reciters - set based on current index
        playingRecitor = reciters[playingChapterIndex!];
      } else {
        playingRecitor = reciters.first;
      }
    }

    final load = ++_playlistLoads;
    _ignoresIndex = true;
    notifyListeners();

    try {
      // Another surah may be tapped, or the player closed, meanwhile.
      bool replaced() => load != _playlistLoads;
      try {
        await onClaimAudioSession?.call();
        await _waitForSafeState();
        if (replaced()) return;
        await _audioPlayer.setAudioSources([]);
        await Future.delayed(const Duration(milliseconds: 50));
        if (replaced()) return;
        await _audioPlayer.setAudioSources(playlist, initialIndex: index);
      } finally {
        if (!replaced()) {
          _ignoresIndex = false;
          _onIndex(_audioPlayer.currentIndex);
        }
      }
      if (replaced()) return;
      await _audioPlayer.play();
    } catch (_) {}
  }

  Future<void> playIndex({int? index}) async {
    if (index != null) {
      _ignoresIndex = false;
      await onClaimAudioSession?.call();
      await _audioPlayer.seek(Duration.zero, index: index);
      _audioPlayer.play();
    }
  }

  Future<void> setAudioSource(String url) async {
    _ignoresIndex = false;
    await onClaimAudioSession?.call();
    await _audioPlayer.setAudioSource(
      AudioSource.uri(Uri.parse(url)),
      initialPosition: Duration.zero,
      preload: true,
    );
  }

  void subscribeToStreams() {
    if (_playerStateSub != null) return;

    _playerStateSub = _audioPlayer.playerStateStream.listen((state) {
      // At the end of the queue just_audio stays `playing` with nothing to
      // play: show it as stopped, so the button offers Play.
      _isPlaying =
          state.playing && state.processingState != ProcessingState.completed;
      notifyListeners();
    });

    _durationSub = _audioPlayer.durationStream.listen((newDuration) {
      _duration = newDuration ?? Duration.zero;
      notifyListeners();
    });

    // high-frequency → no notify here
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      _stallTimer = Timer.periodic(_stallCheckEvery, (_) => _checkStall());
    }
    _positionSub = _audioPlayer.positionStream.listen((newPosition) {
      if (newPosition < const Duration(seconds: 1) &&
          _position > const Duration(seconds: 5)) {
        _positionBeforeRewind = _position;
        _rewoundAt = DateTime.now();
      }
      _position = newPosition;
      if (_position.inSeconds != _lastNotifiedPosition.inSeconds) {
        _lastNotifiedPosition = _position;
      }
    });

    _indexSub = _audioPlayer.currentIndexStream.listen(_onIndex);

    _loopModeSub = _audioPlayer.loopModeStream.listen((event) {
      _loopMode = event;
      notifyListeners();
    });

    _shuffleSub = _audioPlayer.shuffleModeEnabledStream.listen((event) {
      _isShuffled = event;
      notifyListeners();
    });

    _errorSub = _audioPlayer.errorStream.listen(_onPlaybackError);
  }

  /// Selects the surah at [event] in the queue.
  void _onIndex(int? event) {
    if (_ignoresIndex) return;
    _rewoundAt = null;
    if (event != _playingIndex) {
      // Another surah: the spot belonged to the last one.
      _playingIndex = event;
      _seekTarget = null;
      _clearStall();
      if (_waitingAfterStall && event != _resumeIndex) {
        _stopWaitingForNetwork();
      }
    }
    if (event != null) {
      playingChapterIndex = event;
      if (chapters.isNotEmpty && event < chapters.length) {
        playingChapter = chapters[event];
        playingChapterId = playingChapter!.id;
      } else {
        playingChapter = null;
        playingChapterId = null;
      }

      if (reciters.isNotEmpty) {
        if (event >= 0 && event < reciters.length) {
          playingRecitor = reciters[event];
        } else {
          playingRecitor = reciters.first;
        }
      } else {
        playingRecitor = null;
      }

      notifyListeners();
    }
  }

  Future<void> _onPlaybackError(PlayerException error) async {
    Log.e('Playback error: ${error.code} ${error.message}');
    if (waitingForNetwork.value) return;
    final rewoundAt = _rewoundAt;
    final rewoundBeforeError =
        rewoundAt != null &&
        DateTime.now().difference(rewoundAt) < const Duration(seconds: 15);
    final resumeIndex = _audioPlayer.currentIndex;
    final resumePosition =
        rewoundBeforeError ? _positionBeforeRewind : _position;
    if (await _reloadQueue(resumeIndex, resumePosition)) return;
    if (await _checkInternet()) {
      // The file may have been deleted: stream it.
      await _reloadQueue(resumeIndex, resumePosition, online: true);
      return;
    }
    if (waitingForNetwork.value) return;

    _waitForNetwork(resumeIndex, resumePosition);
  }

  Future<void> _resumeWhenOnline() async {
    if (_isCheckingConnection) return;
    _isCheckingConnection = true;
    final online = await _checkInternet();
    _isCheckingConnection = false;
    if (!online || !waitingForNetwork.value) return;

    // After a stall the player is still loaded: it only has to go back to the
    // spot, also when paused.
    final stillLoaded =
        _waitingAfterStall &&
        _audioPlayer.processingState != ProcessingState.idle;
    _stopWaitingForNetwork();
    if (stillLoaded) {
      if (!await _reloadQueue(_resumeIndex, _resumePosition)) {
        await _audioPlayer.seek(_resumePosition, index: _resumeIndex);
      }
      return;
    }
    // A failed source leaves the player idle with `playing` still true, so it
    // has to be reloaded; skip if the user paused while offline. `load()` would
    // restart from the queue's original start, so reload at the saved spot.
    if (!_audioPlayer.playing) return;
    try {
      await _audioPlayer.setAudioSources(
        _refreshedQueue() ?? List.of(_audioPlayer.audioSources),
        initialIndex: _resumeIndex,
        initialPosition: _resumePosition,
      );
    } catch (e, stackTrace) {
      Log.e(
        'Error resuming after reconnect: $e',
        error: e,
        stackTrace: stackTrace,
      );
    }
  }

  /// The queue as the device has it now: a stream saved since plays from its
  /// file, and a file deleted since streams. Null when nothing changed.
  List<AudioSource>? _refreshedQueue() {
    final find = savedFileFor;
    final sources = _audioPlayer.audioSources;
    if (find == null || sources.isEmpty) return null;
    var changed = false;
    final out = <AudioSource>[];
    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      final reciter =
          reciters.length == sources.length
              ? reciters[i]
              : reciters.length == 1
              ? reciters.first
              : null;
      final surah = i < chapters.length ? chapters[i] : null;
      AudioSource? replacement;
      if (source is UriAudioSource && reciter != null && surah != null) {
        final path = find(reciter, surah.id);
        if (source.uri.scheme.startsWith('http')) {
          if (path != null) {
            replacement = AudioSource.file(path, tag: source.tag);
          }
        } else if (path == null) {
          final url = streamUrlFor?.call(reciter, surah.id);
          if (url != null) {
            replacement = AudioSource.uri(Uri.parse(url), tag: source.tag);
          }
        }
      }
      out.add(replacement ?? source);
      changed = changed || replacement != null;
    }
    return changed ? out : null;
  }

  /// Reloads the [_refreshedQueue] at [index] and [position], when the surah
  /// at [index] is saved, or [online] so it can stream. The player keeps what
  /// it has loaded after a download or a delete, so this runs when it fails.
  /// Playback goes on if it was playing. Returns false when it didn't reload.
  Future<bool> _reloadQueue(
    int? index,
    Duration position, {
    bool online = false,
  }) async {
    final sources = _refreshedQueue();
    final i = index ?? 0;
    if (sources == null || i >= sources.length) return false;
    final source = sources[i];
    final saved = source is UriAudioSource && source.uri.scheme == 'file';
    if (!saved && !online) return false;
    try {
      await _audioPlayer.setAudioSources(
        sources,
        initialIndex: i,
        initialPosition: position,
      );
      return true;
    } catch (e, stackTrace) {
      Log.e('Error reloading the queue: $e', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// When a stream is waiting for the network but its surah is saved now,
  /// plays the file from where the stream stopped. Returns false otherwise.
  Future<bool> playSavedFileIfStuck() async {
    if (!waitingForNetwork.value) return false;
    if (!await _reloadQueue(_resumeIndex, _resumePosition)) {
      return false;
    }
    _stopWaitingForNetwork();
    if (!_audioPlayer.playing) unawaited(_audioPlayer.play());
    notifyListeners();
    return true;
  }

  /// Where playback waits for sound, while the player's own position runs on
  /// without any (iOS only). Null when the player's position is right.
  Duration? get heldPosition =>
      _waitingAfterStall ? _resumePosition : _stalledAt;

  /// Moves the current surah to [position], also while waiting for the
  /// network: playback then goes on from there.
  Future<void> seekTo(Duration position) {
    _clearStall();
    _seekTarget = position;
    if (waitingForNetwork.value) _resumePosition = position;
    return _audioPlayer.seek(position);
  }

  /// Whether a stream should be playing but has nothing downloaded to play.
  bool get _isOutOfSound {
    if (!_audioPlayer.playing) return false;
    final sources = _audioPlayer.audioSources;
    final index = _audioPlayer.currentIndex ?? 0;
    final source = index < sources.length ? sources[index] : null;
    if (source is! UriAudioSource || !source.uri.scheme.startsWith('http')) {
      return false;
    }
    return switch (_audioPlayer.processingState) {
      ProcessingState.buffering => true,
      ProcessingState.ready =>
        _audioPlayer.position >
            _audioPlayer.bufferedPosition + const Duration(milliseconds: 200),
      _ => false,
    };
  }

  /// Notes where the sound runs out, and waits for the network there when the
  /// device is offline.
  Future<void> _checkStall() async {
    if (_waitingAfterStall) return _checkStallEnded();
    if (waitingForNetwork.value || !_isOutOfSound) return _clearStall();

    final now = DateTime.now();
    if (_stalledAt == null) {
      final position = _audioPlayer.position;
      final target = _seekTarget;
      // Noticed a moment after a seek: the spot is where the user dragged.
      final sinceSeek = target == null ? null : position - target;
      _stalledAt =
          sinceSeek != null &&
                  !sinceSeek.isNegative &&
                  sinceSeek < const Duration(seconds: 3)
              ? target
              : position;
      _stalledSince = now;
    }
    if (_isCheckingStall ||
        now.difference(_stalledSince!) < const Duration(seconds: 1)) {
      return;
    }
    _isCheckingStall = true;
    final online = await _checkInternet();
    _isCheckingStall = false;
    final stalledAt = _stalledAt;
    if (stalledAt == null || waitingForNetwork.value || !_isOutOfSound) return;
    if (online) {
      // Only slow: look again in a second.
      _stalledSince = DateTime.now();
      return;
    }
    final index = _audioPlayer.currentIndex;
    if (await _reloadQueue(index, stalledAt)) return _clearStall();
    // It may have changed while looking for a file.
    if (_stalledAt != stalledAt || waitingForNetwork.value) return;
    _clearStall();
    _waitingAfterStall = true;
    _waitForNetwork(index, stalledAt);
  }

  /// While waiting after a stall: goes on when there is sound again, and
  /// otherwise keeps the silent player from running on to the next surah.
  void _checkStallEnded() {
    if (!_audioPlayer.playing ||
        _audioPlayer.processingState == ProcessingState.idle) {
      _soundSince = null;
      return;
    }
    final ahead = _audioPlayer.position - _resumePosition;
    if (_isOutOfSound) {
      _soundSince = null;
      if (ahead > const Duration(seconds: 2)) {
        unawaited(_audioPlayer.seek(_resumePosition));
      }
      return;
    }
    final now = DateTime.now();
    _soundSince ??= now;
    if (now.difference(_soundSince!) < _stallCheckEvery) return;
    final position = _resumePosition;
    _stopWaitingForNetwork();
    if (ahead > const Duration(seconds: 2)) {
      unawaited(_audioPlayer.seek(position));
    }
  }

  void _clearStall() {
    _stalledAt = null;
    _stalledSince = null;
  }

  /// Shows that playback waits, and tries again from [position] until the
  /// network is back.
  void _waitForNetwork(int? index, Duration position) {
    _resumeIndex = index;
    _resumePosition = position;
    waitingForNetwork.value = true;
    _reconnectTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _resumeWhenOnline(),
    );
  }

  void _stopWaitingForNetwork() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _waitingAfterStall = false;
    _soundSince = null;
    _clearStall();
    waitingForNetwork.value = false;
  }

  getCurrentPlayingSurah({required BuildContext context}) {
    final reciterController = Provider.of<RecitorsProvider>(
      context,
      listen: false,
    );
    if (playingChapter == null) return;
    final currentSurah = reciterController.surahList.firstWhere(
      (element) => element.id == playingChapter!.id,
    );
    return currentSurah;
  }

  /// Wait for the player to be in a safe state (not loading) before operations
  /// Returns true if safe, false if timeout
  Future<bool> _waitForSafeState({
    Duration timeout = const Duration(seconds: 2),
  }) async {
    // Check current state immediately - if already safe, return early
    final currentState = _audioPlayer.playerState;
    if (currentState.processingState == ProcessingState.idle ||
        currentState.processingState == ProcessingState.ready ||
        currentState.processingState == ProcessingState.completed) {
      return true;
    }

    final completer = Completer<bool>();
    Timer? timeoutTimer;
    StreamSubscription<PlayerState>? stateSub;

    void cleanup() {
      stateSub?.cancel();
      timeoutTimer?.cancel();
    }

    timeoutTimer = Timer(timeout, () {
      cleanup();
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    });

    stateSub = _audioPlayer.playerStateStream.listen((state) {
      // Safe states: idle, ready, or completed (not loading or buffering)
      if (state.processingState == ProcessingState.idle ||
          state.processingState == ProcessingState.ready ||
          state.processingState == ProcessingState.completed) {
        cleanup();
        if (!completer.isCompleted) {
          completer.complete(true);
        }
      }
    });

    return completer.future;
  }

  // 🔹 SOFT dispose: what your UI calls when switching surahs
  Future<void> disposePlayer({bool notify = true}) async {
    showHideFloatingPlayer(false, notify: false);

    _isPlaying = false;
    _isLooping = false;
    _playbackSpeed = 1.0;
    _isShuffled = false;

    // Clear playingRecitor to ensure next check doesn't use stale value
    // This is especially important when switching between reciters
    playingRecitor = null;
    _playlistLoads++;
    _ignoresIndex = true;
    _seekTarget = null;
    _stopWaitingForNetwork();

    if (notify) notifyListeners();

    // just stop current audio, keep player and streams
    await _audioPlayer.stop();
    await _audioPlayer.setSpeed(1.0);
    // stop() emits the current index again, and the index listener restores
    // playingRecitor from it: clear it once more so the next surah tap loads
    // the playlist instead of resuming this stopped one.
    playingRecitor = null;
  }

  // 🔹 HARD dispose: called only when provider itself is destroyed
  void _hardDisposePlayer() {
    _playerStateSub?.cancel();
    _durationSub?.cancel();
    _positionSub?.cancel();
    _indexSub?.cancel();
    _loopModeSub?.cancel();
    _shuffleSub?.cancel();
    _errorSub?.cancel();
    _reconnectTimer?.cancel();
    _stallTimer?.cancel();

    _playerStateSub = null;
    _durationSub = null;
    _positionSub = null;
    _indexSub = null;
    _loopModeSub = null;
    _shuffleSub = null;
    _errorSub = null;

    _audioPlayer.dispose();
  }

  void toggleIsPlay() {
    _isPlaying = !_isPlaying;
    notifyListeners();
  }

  /// Whether the queue played to its end.
  bool get hasCompleted =>
      _audioPlayer.processingState == ProcessingState.completed;

  /// After the queue ended the player still counts as playing, so play()
  /// does nothing and a seek leaves it stuck at 0:00: pause it first.
  Future<void> _leaveCompleted() async {
    if (hasCompleted) await _audioPlayer.pause();
  }

  /// Plays the current surah again from the start.
  Future<void> restartCurrent() async {
    try {
      await _leaveCompleted();
      await _audioPlayer.seek(Duration.zero, index: _audioPlayer.currentIndex);
      await play();
    } catch (e, stackTrace) {
      Log.e("Error restarting audio: $e", error: e, stackTrace: stackTrace);
    }
  }

  Future<void> play() async {
    try {
      // Another app player (Azkar, Duas, the mushaf) may hold the single
      // background slot, even while paused: let the app stop it first.
      await onClaimAudioSession?.call();
      if (await playSavedFileIfStuck()) return;
      if (hasCompleted) {
        // Ended: play the last surah again from its start.
        await _leaveCompleted();
        await _audioPlayer.seek(
          Duration.zero,
          index: _audioPlayer.currentIndex,
        );
      }
      await _audioPlayer.play();
      notifyListeners();
    } catch (e, stackTrace) {
      Log.e("Error playing audio: $e", error: e, stackTrace: stackTrace);
    }
  }

  Future<void> pause() async {
    try {
      await _audioPlayer.pause();
      notifyListeners();
    } catch (e, stackTrace) {
      Log.e("Error pausing audio: $e", error: e, stackTrace: stackTrace);
    }
  }

  Future<void> stop() async {
    try {
      await _audioPlayer.stop();
      notifyListeners();
    } catch (e, stackTrace) {
      Log.e("Error stopping audio: $e", error: e, stackTrace: stackTrace);
    }
  }

  Future<void> resume() async {
    try {
      await onClaimAudioSession?.call();
      await _audioPlayer.seek(_audioPlayer.position);
      await _audioPlayer.play();
      notifyListeners();
    } catch (e, stackTrace) {
      Log.e("Error resuming audio: $e", error: e, stackTrace: stackTrace);
    }
  }

  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    if (_isShuffled) {
      _audioPlayer.setShuffleModeEnabled(true);
    } else {
      _audioPlayer.setShuffleModeEnabled(false);
    }
  }

  void playPlaylist() {
    if (_isShuffled) {
      _audioPlayer.shuffle();
    }
    _audioPlayer.play();
  }

  /// Safely seek to next track, handling shuffle mode
  Future<void> seekToNextSafe() async {
    try {
      final sequenceState = _audioPlayer.sequenceState;
      final currentIndex = sequenceState.currentIndex;
      final sequenceLength = sequenceState.sequence.length;
      final indexBefore = currentIndex;

      if (_audioPlayer.shuffleModeEnabled) {
        await _audioPlayer.seekToNext();

        final newSequenceState = _audioPlayer.sequenceState;
        final indexAfter = newSequenceState.currentIndex;

        if (indexAfter == indexBefore) {
          await _audioPlayer.shuffle();
          await _audioPlayer.seekToNext();
        }
      } else {
        if (currentIndex != null && currentIndex < sequenceLength - 1) {
          await _audioPlayer.seekToNext();
        }
      }
    } catch (e, stackTrace) {
      Log.e("Error seekToNextSafe: $e", error: e, stackTrace: stackTrace);
    }
  }

  /// Safely seek to previous track, handling shuffle mode
  Future<void> seekToPreviousSafe() async {
    try {
      final ended = hasCompleted;
      await _leaveCompleted();
      final sequenceState = _audioPlayer.sequenceState;
      final currentIndex = sequenceState.currentIndex;
      final indexBefore = currentIndex;

      if (_audioPlayer.shuffleModeEnabled) {
        if (currentIndex == 0) {
          await _audioPlayer.shuffle();
          final sequenceLength = sequenceState.sequence.length;
          if (sequenceLength > 1) {
            await _audioPlayer.seek(Duration.zero, index: sequenceLength - 1);
          }
        } else {
          await _audioPlayer.seekToPrevious();

          final newSequenceState = _audioPlayer.sequenceState;
          final indexAfter = newSequenceState.currentIndex;

          if (indexAfter == indexBefore) {
            await _audioPlayer.shuffle();
            await _audioPlayer.seekToPrevious();
          }
        }
      } else {
        if (currentIndex != null && currentIndex > 0) {
          await _audioPlayer.seekToPrevious();
        }
      }
      if (ended) await play();
    } catch (e, stackTrace) {
      Log.e("Error seekToPreviousSafe: $e", error: e, stackTrace: stackTrace);
    }
  }

  @override
  void dispose() {
    _hardDisposePlayer();
    super.dispose();
  }
}
