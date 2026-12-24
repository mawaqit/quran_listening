import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mawaqit_quran_listening/src/ui/components/sheet_frame.dart';
import 'package:mawaqit_quran_listening/src/extensions/device_extensions.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:mawaqit_core_logger/mawaqit_core_logger.dart';
import 'package:mawaqit_mobile_i18n/mawaqit_localization.dart';
import 'package:mawaqit_quran_listening/src/utils/helpers/watch_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../../mawaqit_quran_listening.dart';
import '../components/no_internet_dialog.dart';
import 'package:mawaqit_quran_listening/src/utils/listening_utils/wear_connector.dart';

enum QuranPlayerType { surah, ayah }

const double iconSize = 41;
const double iconSplashSize = 25;

class QuranAudioPlayerV3 extends StatefulWidget {
  final SurahModel chapter;
  final List<Reciter> reciters;
  final List<SurahModel> chapters;
  final PlayerType playerType;
  final Reciter? reciterFromAllSaved;

  const QuranAudioPlayerV3({
    required this.chapter,
    this.reciterFromAllSaved,
    required this.reciters,
    required this.chapters,
    required this.playerType,
    super.key,
  });

  @override
  QuranAudioPlayerV3State createState() => QuranAudioPlayerV3State();
}

class QuranAudioPlayerV3State extends State<QuranAudioPlayerV3> {
  bool isSliderDragged = false;
  late AudioPlayerProvider audioManager;
  double? _lastSliderValue;
  bool _isWatchConnected = false;
  // Fits watch button (24 + 2*2 padding) + gap (8) + speed chip (42)
  static const double _headerActionWidth = 78;
  final GlobalKey<TooltipState> _watchTooltipKey = GlobalKey<TooltipState>();

  late final ValueNotifier<bool> _waitingForNetwork;

  @override
  void initState() {
    super.initState();
    _waitingForNetwork = context.read<AudioPlayerProvider>().waitingForNetwork;
    _waitingForNetwork.addListener(_onWaitingForNetworkChanged);
    setAudio();
    _checkWatchConnection();
  }

  @override
  void dispose() {
    _waitingForNetwork.removeListener(_onWaitingForNetworkChanged);
    super.dispose();
  }

  /// Streaming fails silently when offline; tell the user why it stopped.
  /// The dialog closes itself once playback resumes.
  void _onWaitingForNetworkChanged() {
    if (!_waitingForNetwork.value || !mounted) return;
    showNoInternetDialog(context, waitingForNetwork: _waitingForNetwork);
  }

  Future<void> _checkWatchConnection() async {
    final watchInfo = await WearConnector.isWatchConnected();
    final connected = watchInfo['connected'] as bool;
    if (mounted) {
      setState(() {
        _isWatchConnected = connected;
      });
      if (connected) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Slight delay to ensure layout is ready before showing tooltip
          Future.delayed(const Duration(milliseconds: 200), () {
            _watchTooltipKey.currentState?.ensureTooltipVisible();
          });
        });
      }
    }
  }

  Future setAudio() async {
    SchedulerBinding.instance.addPostFrameCallback((callback) async {
      final artUri = await _loadAssetIconAsUri();

      if (!mounted) return;
      audioManager = context.read<AudioPlayerProvider>();

      // ===== your existing logic starts =====
      if (widget.playerType == audioManager.playerType) {
        if (widget.playerType == PlayerType.allSavedSurahs) {
          if (widget.reciterFromAllSaved?.id ==
                  audioManager.currentReciterDetail?.id &&
              widget.chapter.id == audioManager.playingChapter?.id) {
            ///Already Playing the same Chapter from Same Section
            audioManager.play();
            audioManager.showHideFloatingPlayer(
              context: context,
              false,
              notify: false,
            );
            return;
          } else {
            ///Playing Other Chapter
            int chapterIndex = audioManager.chapters.indexWhere(
              (element) => element.id == widget.chapter.id,
            );
            if (chapterIndex != -1) {
              final downloadedManager = context.read<DownloadController>();
              List<AudioSource> playlist = [];

              ///Playing Other Surah/Chapter from same section
              for (int ind = 0; ind < widget.chapters.length; ind++) {
                final chap = widget.chapters[ind];
                String? path = downloadedManager.singleSavedRecitation(
                  reciterId: widget.reciters[ind].id,
                  recitationId: chap.id,
                );
                if (path != null) {
                  playlist.add(
                    AudioSource.file(
                      path,
                      tag: MediaItem(
                        id: chap.id.toString(),
                        title: (chap.name ?? '').trim(),
                        album: widget.reciters[ind].reciterName,
                        artUri: artUri,
                        artist: widget.reciters[ind].reciterName,
                        displaySubtitle: widget.reciters[ind].reciterName,
                      ),
                    ),
                  );
                } else {
                  // Use the proper server URL for non-downloaded recitations
                  final serverUrl = widget.reciters[ind].serverUrl ?? '';
                  if (serverUrl.isNotEmpty) {
                    final audioUrl =
                        '$serverUrl${chap.id.toString().padLeft(3, '0')}.mp3';
                    playlist.add(
                      AudioSource.uri(
                        Uri.parse(audioUrl),
                        tag: MediaItem(
                          id: chap.id.toString(),
                          title: (chap.name ?? '').trim(),
                          album: widget.reciters[ind].reciterName,
                          artist: widget.reciters[ind].reciterName,
                          artUri: artUri,
                          displaySubtitle: widget.reciters[ind].reciterName,
                        ),
                      ),
                    );
                  }
                }
              }

              // Find the correct index in the new playlist matching both chapter and reciter
              int newPlaylistIndex = -1;
              if (widget.reciterFromAllSaved != null) {
                for (int i = 0; i < widget.chapters.length; i++) {
                  if (widget.chapters[i].id == widget.chapter.id &&
                      i < widget.reciters.length &&
                      widget.reciters[i].id == widget.reciterFromAllSaved!.id) {
                    newPlaylistIndex = i;
                    break;
                  }
                }
              }
              // Fallback to chapter ID only if reciter match not found
              if (newPlaylistIndex == -1) {
                newPlaylistIndex = widget.chapters.indexWhere(
                  (element) => element.id == widget.chapter.id,
                );
              }
              if (newPlaylistIndex == -1) {
                newPlaylistIndex = 0;
              }

              audioManager.setPlaylist(
                playlist,
                widget.chapters,
                widget.reciters,
                widget.playerType,
                index: newPlaylistIndex,
              );
              audioManager.audioPlayer.setLoopMode(LoopMode.off);
              audioManager.showHideFloatingPlayer(
                context: context,
                false,
                notify: false,
              );
              return;
            } else {
              ///Play other section
              audioManager.disposePlayer(notify: false);
            }
          }
        } else {
          // this is the "not allSavedSurahs" branch (Liked/All Recitators tabs)
          final reciter = widget.reciters.first;
          final Reciter? currentlyPlayingReciter = audioManager.playingRecitor;

          // Strict check: same reciter, same playerType, AND playlist reciters must match
          // This prevents issues when switching between reciters, especially for 1st reciter's 1st surah
          final bool isSameReciter =
              currentlyPlayingReciter != null &&
              reciter.id == currentlyPlayingReciter.id;
          final bool isSamePlayerType =
              audioManager.playerType == widget.playerType;
          final bool playlistRecitersMatch =
              audioManager.reciters.isNotEmpty &&
              audioManager.reciters.length == widget.reciters.length &&
              audioManager.reciters.first.id == widget.reciters.first.id;

          if (isSameReciter && isSamePlayerType && playlistRecitersMatch) {
            // same reciter as current player with matching playlist
            if (audioManager.playingChapter?.id == widget.chapter.id) {
              audioManager.play();
              audioManager.showHideFloatingPlayer(
                context: context,
                false,
                notify: false,
              );
              return;
            } else {
              final chapterIndex = audioManager.chapters.indexWhere(
                (element) => element.id == widget.chapter.id,
              );
              if (chapterIndex != -1) {
                await audioManager.playIndex(index: chapterIndex);
                audioManager.showHideFloatingPlayer(
                  context: context,
                  false,
                  notify: false,
                );
                return;
              } else {
                // chapter not found in current playlist, need to rebuild
                audioManager.disposePlayer(notify: false);
              }
            }
          } else {
            // Different reciter OR different playerType OR playlist doesn't match → dispose and rebuild playlist
            // Always stop and rebuild to ensure correct audio source
            audioManager.disposePlayer(notify: false);
          }
        }
      } else {
        ///Play other section
        audioManager.disposePlayer(notify: false);
      }

      final downloadedManager = context.read<DownloadController>();
      List<AudioSource> playlist = [];
      if (widget.playerType == PlayerType.allSavedSurahs) {
        ///Building Playlist for all Saved Surahs
        for (int ind = 0; ind < widget.chapters.length; ind++) {
          final chap = widget.chapters[ind];
          String? path = downloadedManager.singleSavedRecitation(
            reciterId: widget.reciters[ind].id,
            recitationId: chap.id,
          );
          if (path != null) {
            playlist.add(
              AudioSource.file(
                path,
                tag: MediaItem(
                  id: chap.id.toString(),
                  title: (chap.name ?? '').trim(),
                  album: widget.reciters[ind].reciterName,
                  artUri: artUri,
                  artist: widget.reciters[ind].reciterName,
                  displaySubtitle: widget.reciters[ind].reciterName,
                ),
              ),
            );
          } else {
            // Use the proper server URL for non-downloaded recitations
            final serverUrl = widget.reciters[ind].serverUrl ?? '';
            if (serverUrl.isNotEmpty) {
              final audioUrl =
                  '$serverUrl${chap.id.toString().padLeft(3, '0')}.mp3';
              playlist.add(
                AudioSource.uri(
                  Uri.parse(audioUrl),
                  tag: MediaItem(
                    id: chap.id.toString(),
                    title: (chap.name ?? '').trim(),
                    album: widget.reciters[ind].reciterName,
                    artUri: artUri,
                    artist: widget.reciters[ind].reciterName,
                    displaySubtitle: widget.reciters[ind].reciterName,
                  ),
                ),
              );
            }
          }
        }
      } else if (widget.playerType == PlayerType.reciterSavedSurahs) {
        ///Building Playlist for all Saved Surahs
        for (int ind = 0; ind < widget.chapters.length; ind++) {
          final chap = widget.chapters[ind];
          String? path = downloadedManager.singleSavedRecitation(
            reciterId: widget.reciters.first.id,
            recitationId: chap.id,
          );
          if (path != null) {
            playlist.add(
              AudioSource.file(
                path,
                tag: MediaItem(
                  id: chap.id.toString(),
                  title: (chap.name ?? '').trim(),
                  album: widget.reciters.first.reciterName,
                  artUri: artUri,
                  artist: widget.reciters.first.reciterName,
                  displaySubtitle: widget.reciters.first.reciterName,
                ),
              ),
            );
          }
        }
      } else {
        ///Building Playlist
        final reciter = widget.reciters.first;
        for (int i = 0; i < widget.chapters.length; i++) {
          String? path = downloadedManager.singleSavedRecitation(
            reciterId: reciter.id,
            recitationId: widget.chapters[i].id,
          );
          if (path == null) {
            if (reciter.serverUrl != null &&
                (reciter.serverUrl?.isNotEmpty ?? false)) {
              playlist.add(
                AudioSource.uri(
                  Uri.parse(
                    '${reciter.serverUrl ?? ''}${widget.chapters[i].id.toString().padLeft(3, '0')}.mp3',
                  ),
                  tag: MediaItem(
                    id: widget.chapters[i].id.toString(),
                    title: (widget.chapters[i].name ?? '').trim(),
                    album: reciter.reciterName,
                    artist: reciter.reciterName,
                    artUri: artUri,
                    displaySubtitle: reciter.reciterName,
                  ),
                ),
              );
            }
          } else {
            playlist.add(
              AudioSource.file(
                path,
                tag: MediaItem(
                  id: widget.chapters[i].id.toString(),
                  title: (widget.chapters[i].name ?? '').trim(),
                  artUri: artUri,
                  artist: reciter.reciterName,
                  displaySubtitle: reciter.reciterName,
                  album: reciter.reciterName,
                ),
              ),
            );
          }
        }
      }

      ///Multiple Items
      if (playlist.isNotEmpty) {
        // Find the correct index for the selected chapter
        int selectedIndex = widget.chapters.indexWhere(
          (element) => element.id == widget.chapter.id,
        );
        if (selectedIndex == -1) {
          selectedIndex = 0;
        }

        audioManager.setPlaylist(
          playlist,
          widget.chapters,
          widget.reciters,
          widget.playerType,
          index: selectedIndex,
        );

        audioManager.audioPlayer.setLoopMode(LoopMode.off);
        Future.delayed(const Duration(milliseconds: 100));
        audioManager.subscribeToStreams();
      } else {
        Log.w('No valid audio sources in playlist');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    audioManager = context.watch<AudioPlayerProvider>();
    final audioPlayer = audioManager.audioPlayer;
    final currentSurahId = audioManager.playingChapter?.id.toString() ?? '';
    final currentSurahName = audioManager.playingChapter?.name ?? '';
    final currentReciterName =
        audioManager.reciters.isNotEmpty
            ? audioManager.playingRecitor?.reciterName ?? ''
            : '';
    final currentSurahLabel = [
      currentSurahId,
      currentSurahName,
    ].where((part) => part.isNotEmpty).join(' - ');
    final playPauseLabel =
        audioPlayer.processingState == ProcessingState.completed
            ? context.semanticTr.semantic_replay_current_surah
            : audioManager.isPlaying
            ? context.semanticTr.semantic_pause_current_surah
            : context.semanticTr.semantic_play_current_surah;

    return Container(
      key: const Key('audio_player_bottom_sheet'),
      padding: const EdgeInsets.symmetric(vertical: 26),
      decoration: BoxDecoration(
        color:
            context.isDark
                ? Colors.transparent
                : context.colorScheme.primary.withOpacity(0.04),
      ),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Same width as the close-button slot so the title stays centred
                        SizedBox(
                          width: _headerActionWidth,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_isWatchConnected)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  // Compact so it never grows the row taller than the speed chip
                                  child: IconButton(
                                    key: const Key('watch_play_icon'),
                                    tooltip:
                                        '${context.semanticTr.semantic_open_play_on_watch_options_for} $currentSurahName',
                                    padding: const EdgeInsets.all(2),
                                    constraints: const BoxConstraints(),
                                    style: const ButtonStyle(
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    icon: Icon(
                                      Platform.isIOS
                                          ? WatchIcons.apple_watch
                                          : WatchIcons.android_watch,
                                      color: context.colorScheme.primaryFixed,
                                    ),
                                    onPressed: () async {
                                      // Build current audio URL like elsewhere
                                      // Prefer the playing reciter: it can differ from the
                                      // page's reciter (e.g. a surah played from another reciter).
                                      final serverUrl =
                                          audioManager
                                              .playingRecitor
                                              ?.serverUrl ??
                                          audioManager.reciter?.serverUrl ??
                                          '';
                                      final chapterId =
                                          audioManager.playingChapter?.id;
                                      if (serverUrl.isEmpty ||
                                          chapterId == null) {
                                        return;
                                      }
                                      final audioUrl =
                                          '$serverUrl${chapterId.toString().padLeft(3, '0')}.mp3';

                                      // Pause current playback while opening the sheet
                                      await audioPlayer.pause();

                                      showFramedModalBottomSheet(
                                        context: context,
                                        backgroundColor:
                                            context.colorScheme.surface,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.only(
                                            topLeft: Radius.circular(10),
                                            topRight: Radius.circular(10),
                                          ),
                                        ),
                                        builder:
                                            (
                                              ctx,
                                            ) => WatchPlaybackConfirmationBottomSheet(
                                              surahName:
                                                  audioManager
                                                      .playingChapter
                                                      ?.name ??
                                                  '',
                                              onPlayOnWatch: () async {
                                                await WearConnector.sendRecitorUrl({
                                                  'reciterName':
                                                      audioManager
                                                          .playingRecitor
                                                          ?.reciterName,
                                                  'mushaf':
                                                      audioManager
                                                          .currentReciterDetail
                                                          ?.mainReciterId,
                                                  'style':
                                                      audioManager
                                                          .currentReciterDetail
                                                          ?.style,
                                                  'totalSurah':
                                                      audioManager
                                                          .currentReciterDetail
                                                          ?.totalSurah,
                                                  'url': audioUrl,
                                                  'id':
                                                      audioManager
                                                          .playingChapter
                                                          ?.id,
                                                  'surahName':
                                                      audioManager
                                                          .playingChapter
                                                          ?.name,
                                                });
                                                Navigator.pop(ctx);
                                              },
                                              onPlayOnPhone: () {
                                                Navigator.pop(ctx);
                                                audioManager.play();
                                              },
                                            ),
                                      );
                                    },
                                  ),
                                ),
                              SpeedChip(
                                key: const Key('playback_speed_chip'),
                                speed: audioManager.playbackSpeed,
                                onTap: () => audioManager.cyclePlaybackSpeed(),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    currentSurahLabel,
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: context.colorScheme.primaryFixed,
                                    ),
                                  ),
                                  Text(
                                    currentReciterName,
                                    style: TextStyle(
                                      fontSize: context.sp(10),
                                      color: context.colorScheme.primaryFixed,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              )
                              .excludeSemantics(excluding: true)
                              .semantic(
                                context: context,
                                header: true,
                                label:
                                    '${context.semanticTr.semantic_now_playing_surah} $currentSurahLabel. ${context.semanticTr.semantic_recited_by} $currentReciterName.',
                              ),
                        ),
                        SizedBox(
                          width: _headerActionWidth,
                          child: Align(
                            alignment: AlignmentDirectional.topEnd,
                            child: CircularButton(
                              icon: Icons.keyboard_arrow_down,
                              iconColor: context.colorScheme.primaryFixed,
                              label:
                                  context.semanticTr.semantic_minimize_player,
                              size: 32,
                              borderColor: context.colorScheme.primaryFixed,
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                audioManager.showHideFloatingPlayer(
                                  true,
                                  context: context,
                                );
                                Navigator.pop(context);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),

                  // ===== slider with StreamBuilder =====
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: StreamBuilder<Duration>(
                      stream: audioPlayer.positionStream,
                      builder: (context, snapshot) {
                        final livePosition = snapshot.data ?? Duration.zero;
                        final total = audioManager.duration;
                        final effectivePosition =
                            isSliderDragged
                                ? Duration(
                                  seconds: (_lastSliderValue ?? 0).toInt(),
                                )
                                : livePosition;

                        final maxSeconds = total.inSeconds.toDouble();
                        double currentSeconds =
                            effectivePosition.inSeconds.toDouble();
                        if (currentSeconds > maxSeconds && maxSeconds > 0) {
                          currentSeconds = maxSeconds;
                        }

                        return SliderTheme(
                          data: SliderThemeData(
                            overlayShape: SliderComponentShape.noThumb,
                            trackShape: CustomTrackShape(),
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8,
                            ),
                          ),
                          child: Slider(
                            min: 0,
                            max: maxSeconds == 0 ? 1 : maxSeconds,
                            value: maxSeconds == 0 ? 0 : currentSeconds,
                            activeColor: context.colorScheme.primaryFixed,
                            inactiveColor: context.colorScheme.primaryFixed
                                .withOpacity(0.1),
                            semanticFormatterCallback: (value) {
                              final position = Duration(seconds: value.round());
                              return '${context.semanticTr.semantic_elapsed} ${formatTime(position)} ${context.semanticTr.semantic_of} ${formatTime(total)}';
                            },
                            onChanged: (value) {
                              setState(() {
                                isSliderDragged = true;
                                _lastSliderValue = value;
                              });
                            },
                            onChangeEnd: (value) async {
                              final position = Duration(seconds: value.toInt());
                              await audioPlayer.seek(position);
                              setState(() {
                                isSliderDragged = false;
                                _lastSliderValue = null;
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),

                  // ===== times under the slider =====
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0),
                    child: StreamBuilder<Duration>(
                      stream: audioPlayer.positionStream,
                      builder: (context, snapshot) {
                        final livePosition = snapshot.data ?? Duration.zero;
                        final total = audioManager.duration;
                        final effectivePosition =
                            isSliderDragged
                                ? Duration(
                                  seconds: (_lastSliderValue ?? 0).toInt(),
                                )
                                : livePosition;
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatTime(effectivePosition),
                              style: TextStyle(
                                fontSize: 16,
                                color: context.colorScheme.primaryFixed,
                              ),
                            ),
                            Text(
                              formatTime(total - effectivePosition),
                              style: TextStyle(
                                fontSize: 16,
                                color: context.colorScheme.primaryFixed,
                              ),
                            ),
                          ],
                        ).excludeSemantics().semantic(
                          context: context,
                          label:
                              '${context.semanticTr.semantic_playback_time_elapsed} ${formatTime(effectivePosition)}. ${context.semanticTr.semantic_remaining} ${formatTime(total - effectivePosition)}.',
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 15),

                  // ===== controls row (kept same) =====
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          splashRadius: iconSplashSize,
                          tooltip:
                              audioPlayer.shuffleModeEnabled
                                  ? context.semanticTr.semantic_turn_shuffle_off
                                  : context.semanticTr.semantic_turn_shuffle_on,
                          icon: SvgImageAsset(
                            'assets/icons/shuffle.svg',
                            color: context.colorScheme.primaryFixed,
                            width: audioPlayer.shuffleModeEnabled ? 30 : 20,
                          ),
                          onPressed: () async {
                            final newShuffleState =
                                !audioPlayer.shuffleModeEnabled;
                            await audioPlayer.setShuffleModeEnabled(
                              newShuffleState,
                            );
                            // When enabling shuffle, ensure the sequence is actually shuffled
                            if (newShuffleState) {
                              await audioPlayer.shuffle();
                            }
                          },
                        ),
                        Visibility(
                          visible:
                              audioPlayer.shuffleModeEnabled ||
                              audioManager.playingChapterIndex != 0,
                          maintainState: true,
                          maintainAnimation: true,
                          maintainSize: true,
                          child: IconButton(
                            splashRadius: iconSplashSize,
                            tooltip: context.semanticTr.semantic_previous_surah,
                            icon: SvgImageAsset(
                              context.isRtl
                                  ? 'assets/icons/ic_next_round.svg'
                                  : 'assets/icons/ic_previous_round.svg',
                              color: context.colorScheme.primaryFixed,
                            ),
                            onPressed: () async {
                              await audioManager.seekToPreviousSafe();
                            },
                          ),
                        ),
                        CircularButton(
                          icon:
                              audioPlayer.processingState ==
                                      ProcessingState.completed
                                  ? Icons.replay_rounded
                                  : audioManager.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                          iconColor: context.colorScheme.primaryFixed,
                          label: playPauseLabel,
                          size: 62,
                          iconSize: 40,
                          color: context.colorScheme.primaryFixed.withOpacity(
                            0.09,
                          ),
                          borderColor: Colors.transparent,
                          onTap: () async {
                            if (audioPlayer.processingState ==
                                ProcessingState.completed) {
                              audioPlayer.seek(Duration.zero, index: 0);
                            } else if (audioManager.isPlaying) {
                              await audioPlayer.pause();
                            } else {
                              await audioManager.play();
                            }
                          },
                        ),
                        Visibility(
                          visible:
                              audioPlayer.shuffleModeEnabled ||
                              audioManager.nextChapter != null,
                          maintainState: true,
                          maintainAnimation: true,
                          maintainSize: true,
                          child: IconButton(
                            splashRadius: iconSplashSize,
                            tooltip: context.semanticTr.semantic_next_surah,
                            icon: SvgImageAsset(
                              context.isRtl
                                  ? 'assets/icons/ic_previous_round.svg'
                                  : 'assets/icons/ic_next_round.svg',
                              color: context.colorScheme.primaryFixed,
                            ),
                            onPressed: () async {
                              await audioManager.seekToNextSafe();
                            },
                          ),
                        ),
                        IconButton(
                          splashRadius: iconSplashSize,
                          icon: SvgImageAsset(
                            'assets/icons/loop.svg',
                            color: context.colorScheme.primaryFixed,
                            width:
                                audioPlayer.loopMode == LoopMode.one ? 30 : 20,
                          ),
                          tooltip:
                              audioPlayer.loopMode == LoopMode.one
                                  ? context
                                      .semanticTr
                                      .semantic_turn_repeat_current_surah_off
                                  : context
                                      .semanticTr
                                      .semantic_turn_repeat_current_surah_on,
                          onPressed: () async {
                            await audioPlayer.setLoopMode(
                              audioPlayer.loopMode == LoopMode.one
                                  ? LoopMode.off
                                  : LoopMode.one,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String formatTime(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = twoDigits(duration.inHours);
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return [if (duration.inHours > 0) hours, minutes, seconds].join(':');
  }
}

class CustomTrackShape extends RoundedRectSliderTrackShape {
  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    const trackHeight = 8.0;
    final trackLeft = offset.dx;
    final trackTop = offset.dy + (parentBox.size.height - trackHeight) / 2;
    final trackWidth = parentBox.size.width;
    return Rect.fromLTWH(trackLeft, trackTop, trackWidth, trackHeight);
  }
}

Future<Uri> _loadAssetIconAsUri() async {
  // Load asset from package - use package path format
  final byteData = await rootBundle.load(
    'packages/mawaqit_quran_listening/assets/icons/media_logo.png',
  );
  final tempDir = await getTemporaryDirectory();
  final file = File('${tempDir.path}/audio_icon.png');
  await file.writeAsBytes(byteData.buffer.asUint8List());
  return file.uri;
}
