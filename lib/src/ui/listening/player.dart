import 'dart:math' as math;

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
import 'downloads_screen.dart' show listeningHidesNavbar;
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
      backgroundColor: ListeningColors.of(context).bg,
      barrierColor: ListeningColors.of(context).scrim,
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
    // `.player{height:60%}`: the art grows up to 220 and the seek bar and
    // controls sit at the bottom (`.pl-low{margin-top:auto}`).
    final scale = MediaQuery.textScalerOf(context);
    final bottom = 8 + MediaQuery.paddingOf(context).bottom;
    final fixed =
        6 + // top padding
        40 +
        4 + // handle, gap
        14 +
        56 + // gap, reciter row
        14 +
        16 +
        4 +
        scale.scale(12) * 1.3 + // seek with times
        14 +
        56 + // controls
        bottom;
    final art = (height - fixed).clamp(110.0, 220.0);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 6, 20, bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height - 6 - bottom),
        child: IntrinsicHeight(
          child: Column(
            children: [
              const _MinimiseHandle(),
              const SizedBox(height: 4),
              _ArtPanel(surah: surah, minHeight: art),
              const SizedBox(height: 14),
              _ReciterLine(reciter: reciter, surah: surah),
              const Spacer(),
              const SizedBox(height: 14),
              ValueListenableBuilder<bool>(
                valueListenable: audio.waitingForNetwork,
                builder:
                    (context, waiting, _) =>
                        waiting ? const _WaitingBar() : const SizedBox.shrink(),
              ),
              const _SeekBar(),
              const SizedBox(height: 14),
              const _Controls(),
            ],
          ),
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
          color: c.ink3.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    return Semantics(
      button: true,
      label: context.ls.minimisePlayer,
      excludeSemantics: true,
      child: InkWell(
        key: const Key('player_minimise'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).maybePop(),
        child: SizedBox(
          width: 72,
          height: 40,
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
  const _ArtPanel({required this.surah, this.minHeight = 110});
  final SurahModel surah;
  final double minHeight;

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
      constraints: BoxConstraints(minHeight: minHeight),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: c.raise,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: SurahGlyph(
              surahId: surah.id,
              size: 80,
              lineHeight: 0.8,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 4),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      // 46: 2px padding with a 1.5px accent ring inside it.
                      Container(
                        padding: const EdgeInsets.all(2),
                        foregroundDecoration: BoxDecoration(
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
                                const SizedBox(width: 4),
                                Icon(
                                  ListeningIcons.arrowDown,
                                  size: 16,
                                  color: c.accent,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              recitationLongLabel(reciter),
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
                          strokeWidth: 2.4,
                        ),
                      ),
                    )
                    : Icon(ListeningIcons.download, size: 18, color: c.ink2),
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
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              style: TextStyle(fontSize: 13, color: c.ink2),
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
        final time = TextStyle(
          fontSize: 12,
          color: c.ink3,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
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
            const SizedBox(height: 4),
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
    final rtl = Directionality.of(context) == TextDirection.rtl;

    Widget round({
      required Key key,
      required double size,
      required String label,
      required Widget child,
      VoidCallback? onTap,
      Color? fill,
      List<BoxShadow>? shadow,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      // `.cb[disabled]{opacity:.3}`
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: InkResponse(
          key: key,
          onTap: onTap,
          radius: size / 2,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              boxShadow: shadow,
            ),
            child: Center(child: child),
          ),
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
            alignment: Alignment.center,
            children: [
              Icon(
                ListeningIcons.repeat,
                size: 22,
                color: loop == LoopMode.off ? c.ink3 : c.accent,
              ),
              if (loop == LoopMode.one)
                PositionedDirectional(
                  end: 5,
                  top: 6,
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
                          fontWeight: FontWeight.w800,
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
          child: Transform.flip(
            flipX: rtl,
            child: Icon(ListeningIcons.previous, size: 26, color: c.ink),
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
              shadow: [
                BoxShadow(
                  color: c.accent,
                  offset: const Offset(0, 6),
                  blurRadius: 14,
                  spreadRadius: -10,
                ),
              ],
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
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: c.onAccent,
                        ),
                      )
                      : Icon(
                        playing ? ListeningIcons.pause : ListeningIcons.play,
                        size: 15,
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
          child: Transform.flip(
            flipX: rtl,
            child: Icon(ListeningIcons.next, size: 26, color: c.ink),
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
              letterSpacing: -0.15,
              fontFeatures: const [FontFeature.tabularFigures()],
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

/// The floating mini player (prototype `.mini.card`). The Listening shell
/// lays it over every screen, 4px above the navbar. It shows whenever a
/// surah is loaded (playing or paused) and the full player is closed.
class ListeningMiniPlayer extends StatelessWidget {
  const ListeningMiniPlayer({super.key});

  /// `cubic-bezier(.16,1,.3,1)`.
  static const Curve _out = Cubic(0.16, 1, 0.3, 1);

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final surah = audio.playingChapter;
    final reciter = audio.playingRecitor;
    return ValueListenableBuilder<bool>(
      valueListenable: listeningHidesNavbar,
      builder:
          (context, selecting, _) => ValueListenableBuilder<bool>(
            valueListenable: listeningPlayerOpen,
            builder: (context, open, _) {
              final loaded = surah != null && reciter != null;
              final visible = loaded && !open && !selecting;
              // In: 460ms (opacity 300ms) after a 140ms pause. Out: 220ms
              // (opacity 160ms), straight away.
              final slide =
                  visible
                      ? const Duration(milliseconds: 600)
                      : const Duration(milliseconds: 220);
              final slideCurve =
                  visible
                      ? const Interval(140 / 600, 1, curve: _out)
                      : Curves.ease;
              return IgnorePointer(
                ignoring: !visible,
                child: ExcludeSemantics(
                  excluding: !visible,
                  child: AnimatedSlide(
                    duration: slide,
                    curve: slideCurve,
                    offset:
                        visible
                            ? Offset.zero
                            : const Offset(
                              0,
                              28 / ListeningTokens.miniPlayerHeight,
                            ),
                    child: AnimatedScale(
                      duration: slide,
                      curve: slideCurve,
                      scale: visible ? 1 : 0.97,
                      child: AnimatedOpacity(
                        duration:
                            visible
                                ? const Duration(milliseconds: 440)
                                : const Duration(milliseconds: 160),
                        curve:
                            visible
                                ? const Interval(
                                  140 / 440,
                                  1,
                                  curve: Curves.ease,
                                )
                                : Curves.ease,
                        opacity: visible ? 1 : 0,
                        child:
                            loaded
                                ? _MiniCard(surah: surah, reciter: reciter)
                                : const SizedBox(
                                  height: ListeningTokens.miniPlayerHeight,
                                ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({required this.surah, required this.reciter});
  final SurahModel surah;
  final Reciter reciter;

  static const _purple = Color(0xFF490094);
  static const _radius = BorderRadius.all(
    Radius.circular(ListeningTokens.radiusMiniPlayer),
  );

  @override
  Widget build(BuildContext context) {
    final audio = context.read<AudioPlayerProvider>();
    final player = audio.audioPlayer;
    final ls = context.ls;
    final name = (surah.name ?? '').trim();
    const white = Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ListeningTokens.miniPlayerSideInset,
      ),
      child: Semantics(
        button: true,
        label: '$name, ${reciter.reciterName}',
        child: Container(
          key: const Key('listening_mini_player'),
          height: ListeningTokens.miniPlayerHeight,
          decoration: const BoxDecoration(
            gradient: ListeningColors.miniPlayer,
            borderRadius: _radius,
            boxShadow: [
              BoxShadow(
                color: Color(0xBF490094),
                offset: Offset(0, 18),
                blurRadius: 34,
                spreadRadius: -16,
              ),
              BoxShadow(
                color: Color(0x591C182B),
                offset: Offset(0, 2),
                blurRadius: 6,
                spreadRadius: -2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: _radius,
            child: Stack(
              children: [
                // Star pattern down the end edge, white at 7%.
                const PositionedDirectional(
                  top: 0,
                  bottom: 0,
                  end: -6,
                  width: 44,
                  child: IgnorePointer(
                    child: CustomPaint(painter: _StarColumnPainter()),
                  ),
                ),
                // Inset highlight along the top edge.
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 1,
                  child: ColoredBox(color: Color(0x24FFFFFF)),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: _radius,
                    onTap: () => showFullPlayer(context),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 8,
                        end: 6,
                      ),
                      child: StreamBuilder<PlayerState>(
                        stream: player.playerStateStream,
                        initialData: player.playerState,
                        builder: (context, snap) {
                          final state = snap.data ?? player.playerState;
                          final playing = state.playing;
                          final buffering = _isBuffering(state);
                          return Row(
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: white.withValues(alpha: 0.16),
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: _SquarePhoto(
                                    reciter: reciter,
                                    size: 46,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: white,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    _MiniSub(
                                      reciter: reciter,
                                      playing: playing,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _MiniPlayButton(
                                playing: playing,
                                buffering: buffering,
                                label:
                                    buffering
                                        ? ls.loading
                                        : playing
                                        ? ls.pauseSurah(name)
                                        : ls.playSurah(name),
                                onPressed:
                                    () =>
                                        playing ? audio.pause() : audio.play(),
                              ),
                              const SizedBox(width: 12),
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
                                              : () {})
                                          : audio.disposePlayer,
                                  child: SizedBox.square(
                                    dimension: 44,
                                    child: Icon(
                                      playing
                                          ? ListeningIcons.next
                                          : ListeningIcons.close,
                                      size: playing ? 20 : 14,
                                      color: white,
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Reciter name (" · Paused" when paused), or "Waiting for connection".
class _MiniSub extends StatelessWidget {
  const _MiniSub({required this.reciter, required this.playing});
  final Reciter reciter;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final audio = context.read<AudioPlayerProvider>();
    return ValueListenableBuilder<bool>(
      valueListenable: audio.waitingForNetwork,
      builder: (context, waiting, _) {
        if (waiting) {
          const warn = Color(0xFFFFD2CC);
          return Row(
            children: [
              const Icon(ListeningIcons.offline, size: 13, color: warn),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  ls.waitingForConnection,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: warn),
                ),
              ),
            ],
          );
        }
        return Text(
          playing
              ? reciter.reciterName
              : '${reciter.reciterName} · ${ls.paused}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withValues(alpha: 0.74),
          ),
        );
      },
    );
  }
}

/// 48px white disc with a purple play / pause glyph. While playing a thin
/// ring (r 19, stroke 1.6) shows the progress; while loading a spinner
/// replaces the glyph.
class _MiniPlayButton extends StatelessWidget {
  const _MiniPlayButton({
    required this.playing,
    required this.buffering,
    required this.label,
    required this.onPressed,
  });

  final bool playing;
  final bool buffering;
  final String label;
  final VoidCallback onPressed;

  static const _purple = _MiniCard._purple;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('mini_play_pause'),
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 48,
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Padding(
                padding: EdgeInsets.all(2),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: SizedBox.expand(),
                ),
              ),
              if (playing && !buffering)
                // Circle of radius 19 inside the 48px box.
                Padding(
                  padding: const EdgeInsets.all(24 - 19 - 0.8),
                  child: Transform.flip(
                    flipX: rtl,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<double>(
                        valueListenable: context.listening.progress,
                        builder:
                            (_, value, __) => CustomPaint(
                              size: Size.infinite,
                              painter: ProgressRingPainter(
                                progress: value,
                                color: _purple,
                                trackColor: _purple.withValues(alpha: 0.25),
                                strokeWidth: 1.6,
                              ),
                            ),
                      ),
                    ),
                  ),
                ),
              if (buffering)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _purple,
                  ),
                )
              else
                Icon(
                  playing ? ListeningIcons.pause : ListeningIcons.play,
                  size: 16,
                  color: _purple,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A column of 44px tiles, each an eight-pointed star with its diagonals,
/// centred on the height (CSS `mask: … right -6px center / 44px repeat-y`).
class _StarColumnPainter extends CustomPainter {
  const _StarColumnPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const tile = 44.0;
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0x12FFFFFF);
    final first = size.height / 2 - tile / 2;
    for (
      var y = first - tile * ((first / tile).ceil());
      y < size.height;
      y += tile
    ) {
      final c = Offset(tile / 2, y + tile / 2);
      const h = 9.0;
      canvas.drawRect(
        Rect.fromCenter(center: c, width: 2 * h, height: 2 * h),
        paint,
      );
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 2 * h, height: 2 * h),
        paint,
      );
      canvas.restore();
      canvas.drawLine(Offset(0, y), Offset(tile, y + tile), paint);
      canvas.drawLine(Offset(tile, y), Offset(0, y + tile), paint);
    }
  }

  @override
  bool shouldRepaint(_StarColumnPainter old) => false;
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
