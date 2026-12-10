import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../listening/listening_strings.dart';
import '../../listening/surah_facts.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/audio_provider.dart';
import '../../providers/download_controller.dart';
import '../design/download_chip.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import '../design/progress_play_button.dart';
import '../design/reciter_photo.dart';
import '../design/surah_glyph.dart';
import 'common.dart';
import 'sheets.dart';
import 'tiles.dart';

/// Whether the full player sheet is showing (the mini player hides then).
final ValueNotifier<bool> listeningPlayerOpen = ValueNotifier(false);

/// Opens the full player over everything (root navigator).
Future<void> showFullPlayer(BuildContext context) async {
  if (listeningPlayerOpen.value) return;
  final controller = context.listening;
  listeningPlayerOpen.value = true;
  try {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      barrierColor: const Color(0x6B120A1E),
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(ListeningTokens.radiusSheet),
        ),
      ),
      builder:
          (_) => ChangeNotifierProvider<ListeningController>.value(
            value: controller,
            child: const ListeningFullPlayer(),
          ),
    );
  } finally {
    listeningPlayerOpen.value = false;
  }
}

bool _isBuffering(PlayerState s) =>
    s.processingState == ProcessingState.loading ||
    s.processingState == ProcessingState.buffering;

String formatListeningTime(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

/// The full player: surah, reciter, seek bar and controls (Minimal style).
class ListeningFullPlayer extends StatelessWidget {
  const ListeningFullPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final surah = audio.playingChapter;
    final reciter = audio.playingRecitor ?? audio.currentReciterDetail;
    final height =
        MediaQuery.sizeOf(context).height * ListeningTokens.playerSheetFraction;
    if (surah == null || reciter == null) {
      return SizedBox(height: height);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          6,
          20,
          8 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _MinimiseHandle(),
            _ArtPanel(surah: surah),
            const SizedBox(height: 12),
            _ReciterLine(reciter: reciter, surah: surah),
            ValueListenableBuilder<bool>(
              valueListenable: audio.waitingForNetwork,
              builder:
                  (context, waiting, _) =>
                      waiting ? const _WaitingBar() : const SizedBox(height: 8),
            ),
            const _SeekBar(),
            const SizedBox(height: 14),
            const _Controls(),
          ],
        ),
      ),
    );
  }
}

class _MinimiseHandle extends StatelessWidget {
  const _MinimiseHandle();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    Widget bar(double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        width: 22,
        height: 5,
        decoration: BoxDecoration(
          color: c.tint22,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: context.ls.minimisePlayer,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('player_minimise'),
        onTap: () => Navigator.of(context).maybePop(),
        child: SizedBox(
          width: 72,
          height: 36,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.translate(offset: const Offset(2, 0), child: bar(0.3)),
              Transform.translate(
                offset: const Offset(-2, 0),
                child: bar(-0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArtPanel extends StatelessWidget {
  const _ArtPanel({required this.surah});
  final SurahModel surah;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    final meta = [
      ls.surahNumber(surah.id),
      ls.versesCount(surahVerseCount(surah.id)),
      if (surah.makkia != null) surah.makkia == 1 ? ls.meccan : ls.medinan,
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 110, maxHeight: 220),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.raise,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: ExcludeSemantics(
              child: FittedBox(
                child: SurahGlyph(surahId: surah.id, size: 80, color: c.ink),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            (surah.name ?? '').trim(),
            key: const Key('player_surah_name'),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            meta,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: c.ink3),
          ),
        ],
      ),
    );
  }
}

class _ReciterLine extends StatelessWidget {
  const _ReciterLine({required this.reciter, required this.surah});
  final Reciter reciter;
  final SurahModel surah;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final d = context.watch<DownloadController>();
    final state = surahDownloadState(d, reciter.id, surah.id);
    final progress = surahDownloadProgress(d, reciter.id, surah.id);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: context.ls.changeReciter(reciter.reciterName),
              excludeSemantics: true,
              child: InkWell(
                key: const Key('player_change_reciter'),
                borderRadius: BorderRadius.circular(16),
                onTap: () => showChangeReciterSheet(context, surah, reciter),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: c.accent, width: 1.5),
                        ),
                        child: ReciterPhoto(
                          mainReciterId: reciter.mainReciterId,
                          size: 42,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    reciter.reciterName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: c.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  ListeningIcons.arrowDown,
                                  size: 16,
                                  color: c.accent,
                                ),
                              ],
                            ),
                            Text(
                              recitationShortLabel(reciter),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: c.ink3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (state != SurahDownloadState.downloaded)
            _PlayerDownloadCircle(
              state: state,
              progress: progress,
              onPressed: () {
                if (context.listening.connectivity.isOffline) {
                  showListeningToast(context, context.ls.needsConnection);
                  return;
                }
                context.listening.download(context, reciter, surah);
              },
            ),
        ],
      ),
    );
  }
}

class _PlayerDownloadCircle extends StatelessWidget {
  const _PlayerDownloadCircle({
    required this.state,
    required this.progress,
    required this.onPressed,
  });

  final SurahDownloadState state;
  final double progress;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final busy = state == SurahDownloadState.downloading;
    return Semantics(
      button: true,
      enabled: !busy,
      label:
          busy
              ? context.ls.downloadingPercent((progress * 100).round())
              : context.ls.download,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('player_download'),
        onTap: busy ? null : onPressed,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.tint22, width: 1.5),
          ),
          child: Center(
            child:
                busy
                    ? SizedBox.square(
                      dimension: 20,
                      child: CustomPaint(
                        painter: ProgressRingPainter(
                          progress: progress,
                          color: c.accent,
                          trackColor: c.tint22,
                          strokeWidth: 2,
                        ),
                      ),
                    )
                    : Icon(ListeningIcons.download, size: 18, color: c.accent),
          ),
        ),
      ),
    );
  }
}

class _WaitingBar extends StatelessWidget {
  const _WaitingBar();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.tint7,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(ListeningIcons.offline, size: 16, color: c.bad),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.ls.waitingForConnection,
              style: TextStyle(fontSize: 13, color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// Seek bar: only this widget follows the position.
class _SeekBar extends StatefulWidget {
  const _SeekBar();

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final audio = context.read<AudioPlayerProvider>();
    final controller = context.listening;
    return ValueListenableBuilder<Duration>(
      valueListenable: controller.position,
      builder: (context, position, _) {
        final total = audio.audioPlayer.duration ?? Duration.zero;
        final max = total.inMilliseconds.toDouble();
        final value = (_drag ?? position.inMilliseconds.toDouble()).clamp(
          0.0,
          max > 0 ? max : 1.0,
        );
        final elapsed = Duration(milliseconds: value.round());
        final remaining = total - elapsed;
        final time = TextStyle(fontSize: 12, color: c.ink3);
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: c.accent,
                inactiveTrackColor: c.tint22,
                thumbColor: c.accent,
                overlayShape: SliderComponentShape.noOverlay,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                key: const Key('player_seek'),
                value: value,
                max: max > 0 ? max : 1,
                onChanged: max > 0 ? (v) => setState(() => _drag = v) : null,
                onChangeEnd: (v) async {
                  await audio.audioPlayer.seek(
                    Duration(milliseconds: v.round()),
                  );
                  if (mounted) setState(() => _drag = null);
                },
              ),
            ),
            const SizedBox(height: 6),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                children: [
                  Text(formatListeningTime(elapsed), style: time),
                  const Spacer(),
                  Text(
                    '−${formatListeningTime(remaining.isNegative ? Duration.zero : remaining)}',
                    style: time,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final audio = context.watch<AudioPlayerProvider>();
    final player = audio.audioPlayer;
    final ls = context.ls;
    final hasNext = player.hasNext;
    final speed = audio.playbackSpeed;
    final speedText = '${_trim(speed)}×';
    final loop = player.loopMode;

    Widget round({
      required Key key,
      required double size,
      required String label,
      required Widget child,
      VoidCallback? onTap,
      Color? fill,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: size / 2,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
          child: Center(child: child),
        ),
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        round(
          key: const Key('player_repeat'),
          size: 48,
          label: switch (loop) {
            LoopMode.off => ls.repeatOff,
            LoopMode.one => ls.repeatOne,
            LoopMode.all => ls.repeatAll,
          },
          fill: loop == LoopMode.off ? null : c.tint12,
          onTap: () {
            final next = switch (loop) {
              LoopMode.off => LoopMode.one,
              LoopMode.one => LoopMode.all,
              LoopMode.all => LoopMode.off,
            };
            audio.loopMode = next;
            showListeningToast(context, switch (next) {
              LoopMode.off => ls.repeatOff,
              LoopMode.one => ls.repeatOne,
              LoopMode.all => ls.repeatAll,
            });
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                ListeningIcons.repeat,
                size: 22,
                color: loop == LoopMode.off ? c.ink3 : c.accent,
              ),
              if (loop == LoopMode.one)
                PositionedDirectional(
                  end: -8,
                  top: -6,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.accent,
                    ),
                    child: Center(
                      child: Text(
                        '1',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: c.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        round(
          key: const Key('player_previous'),
          size: 52,
          label: ls.previousSurah,
          onTap:
              player.hasPrevious || player.position > const Duration(seconds: 5)
                  ? () {
                    if (player.position > const Duration(seconds: 5)) {
                      player.seek(Duration.zero);
                    } else {
                      audio.seekToPreviousSafe();
                    }
                  }
                  : null,
          child: Icon(
            ListeningIcons.previous,
            size: 26,
            color: player.hasPrevious ? c.ink : c.ink3.withValues(alpha: 0.4),
          ),
        ),
        StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          initialData: player.playerState,
          builder: (context, snap) {
            final state = snap.data ?? player.playerState;
            final buffering = _isBuffering(state);
            final playing = state.playing;
            return round(
              key: const Key('player_play_pause'),
              size: 56,
              fill: c.accent,
              label:
                  buffering
                      ? ls.loading
                      : playing
                      ? ls.pauseSurah((audio.playingChapter?.name ?? '').trim())
                      : ls.playSurah((audio.playingChapter?.name ?? '').trim()),
              onTap: () => playing ? audio.pause() : audio.play(),
              child:
                  buffering
                      ? SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: c.onAccent,
                        ),
                      )
                      : Icon(
                        playing ? ListeningIcons.pause : ListeningIcons.play,
                        size: 18,
                        color: c.onAccent,
                      ),
            );
          },
        ),
        round(
          key: const Key('player_next'),
          size: 52,
          label: ls.nextSurah,
          onTap: hasNext ? audio.seekToNextSafe : null,
          child: Icon(
            ListeningIcons.next,
            size: 26,
            color: hasNext ? c.ink : c.ink3.withValues(alpha: 0.4),
          ),
        ),
        round(
          key: const Key('player_speed'),
          size: 48,
          label: ls.playbackSpeed(_trim(speed)),
          onTap: audio.cyclePlaybackSpeed,
          child: Text(
            speedText,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: speed == 1 ? c.ink2 : c.accent,
            ),
          ),
        ),
      ],
    );
  }

  static String _trim(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
}

/// The floating Player card above the navbar. Place it at the bottom of the
/// Listening tab (the host decides the exact bottom offset).
class ListeningMiniPlayer extends StatelessWidget {
  const ListeningMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final surah = audio.playingChapter;
    final reciter = audio.playingRecitor;
    return ValueListenableBuilder<bool>(
      valueListenable: listeningPlayerOpen,
      builder: (context, open, _) {
        final visible = !open && surah != null && reciter != null;
        return AnimatedSlide(
          duration: ListeningTokens.medium,
          offset: visible ? Offset.zero : const Offset(0, 0.45),
          child: AnimatedOpacity(
            duration: ListeningTokens.medium,
            opacity: visible ? 1 : 0,
            child:
                visible
                    ? _MiniCard(surah: surah, reciter: reciter)
                    : const SizedBox(height: ListeningTokens.miniPlayerHeight),
          ),
        );
      },
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.surah, required this.reciter});
  final SurahModel surah;
  final Reciter reciter;

  @override
  Widget build(BuildContext context) {
    final audio = context.read<AudioPlayerProvider>();
    final player = audio.audioPlayer;
    final ls = context.ls;
    const white = Colors.white;
    const purple = Color(0xFF490094);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ListeningTokens.miniPlayerSideInset,
      ),
      child: Container(
        key: const Key('listening_mini_player'),
        height: ListeningTokens.miniPlayerHeight,
        decoration: BoxDecoration(
          gradient: ListeningColors.miniPlayer,
          borderRadius: BorderRadius.circular(ListeningTokens.radiusMiniPlayer),
          boxShadow: const [
            BoxShadow(
              color: Color(0x55490094),
              blurRadius: 24,
              offset: Offset(0, 10),
              spreadRadius: -8,
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(
              ListeningTokens.radiusMiniPlayer,
            ),
            onTap: () => showFullPlayer(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: StreamBuilder<PlayerState>(
                stream: player.playerStateStream,
                initialData: player.playerState,
                builder: (context, snap) {
                  final state = snap.data ?? player.playerState;
                  final playing = state.playing;
                  return Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: white.withValues(alpha: 0.16),
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: _SquarePhoto(reciter: reciter, size: 42),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (surah.name ?? '').trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: white,
                              ),
                            ),
                            ValueListenableBuilder<bool>(
                              valueListenable: audio.waitingForNetwork,
                              builder:
                                  (context, waiting, _) =>
                                      waiting
                                          ? Row(
                                            children: [
                                              const Icon(
                                                ListeningIcons.offline,
                                                size: 12,
                                                color: Color(0xFFFFD2CC),
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  ls.waitingForConnection,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    color: Color(0xFFFFD2CC),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                          : Text(
                                            playing
                                                ? reciter.reciterName
                                                : '${reciter.reciterName} · ${ls.paused}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: white.withValues(
                                                alpha: 0.74,
                                              ),
                                            ),
                                          ),
                            ),
                          ],
                        ),
                      ),
                      ProgressPlayButton(
                        key: const Key('mini_play_pause'),
                        isPlaying: playing,
                        isBuffering: _isBuffering(state),
                        progress: context.listening.progress,
                        size: 48,
                        color: white,
                        trackColor: white.withValues(alpha: 0.25),
                        iconColor: purple,
                        discColor: white,
                        semanticLabel:
                            _isBuffering(state)
                                ? ls.loading
                                : playing
                                ? ls.pauseSurah((surah.name ?? '').trim())
                                : ls.playSurah((surah.name ?? '').trim()),
                        onPressed: () => playing ? audio.pause() : audio.play(),
                      ),
                      Semantics(
                        button: true,
                        label: playing ? ls.nextSurah : ls.closePlayer,
                        excludeSemantics: true,
                        child: InkResponse(
                          key: const Key('mini_end_button'),
                          radius: 22,
                          onTap:
                              playing
                                  ? (player.hasNext
                                      ? audio.seekToNextSafe
                                      : null)
                                  : audio.disposePlayer,
                          child: SizedBox.square(
                            dimension: 44,
                            child: Icon(
                              playing
                                  ? ListeningIcons.next
                                  : ListeningIcons.close,
                              size: 20,
                              color: white.withValues(
                                alpha: !playing || player.hasNext ? 1 : 0.4,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SquarePhoto extends StatelessWidget {
  const _SquarePhoto({required this.reciter, required this.size});
  final Reciter reciter;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: FittedBox(
      fit: BoxFit.cover,
      child: ReciterPhoto(
        mainReciterId: reciter.mainReciterId,
        size: size,
        square: true,
      ),
    ),
  );
}
