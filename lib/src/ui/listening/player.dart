import 'dart:async';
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
import 'actions.dart' show listeningNowPlaying;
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
      // The frame draws the sheet (fill, corners, shadow) so a drag moves
      // all of it; the prototype's own drag rule closes it.
      backgroundColor: Colors.transparent,
      elevation: 0,
      enableDrag: false,
      barrierColor: ListeningColors.of(context).scrim,
      constraints: const BoxConstraints(maxWidth: 640),
      // `.player.on{transition:transform 560ms cubic-bezier(.16,1,.3,1)}`,
      // closing 340ms cubic-bezier(.4,0,.6,1).
      sheetAnimationStyle: AnimationStyle(
        duration: const Duration(milliseconds: 560),
        reverseDuration: const Duration(milliseconds: 340),
        curve: const Cubic(.16, 1, .3, 1),
        reverseCurve: const Cubic(.4, 0, .6, 1),
      ),
      builder:
          (_) => ChangeNotifierProvider<ListeningController>.value(
            value: controller,
            child: const _PlayerSheetFrame(child: ListeningFullPlayer()),
          ),
    );
  } finally {
    listeningPlayerOpen.value = false;
  }
}

/// The player sheet itself: page colour, top corners, the prototype's
/// shadow (`0 -18px 40px -18px rgba(10,4,24,.45)`), and drag to close past
/// 90px, or past 30px with a flick over 500px/s.
class _PlayerSheetFrame extends StatefulWidget {
  const _PlayerSheetFrame({required this.child});
  final Widget child;

  @override
  State<_PlayerSheetFrame> createState() => _PlayerSheetFrameState();
}

class _PlayerSheetFrameState extends State<_PlayerSheetFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  )..addListener(() => setState(() => _dy = _from * (1 - _back.value)));
  double _dy = 0;
  double _from = 0;
  bool _closing = false;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d) {
    if (_closing) return;
    _back.stop();
    setState(() => _dy = (_dy + d.delta.dy).clamp(0.0, double.infinity));
  }

  void _end(DragEndDetails d) {
    if (_closing) return;
    final v = d.velocity.pixelsPerSecond.dy;
    if (_dy > 90 || (_dy > 30 && v > 500)) {
      _closing = true;
      Navigator.of(context).maybePop();
      return;
    }
    _from = _dy;
    _back
      ..value = 0
      ..animateTo(1, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    const radius = BorderRadius.vertical(
      top: Radius.circular(ListeningTokens.radiusSheet),
    );
    return GestureDetector(
      onVerticalDragUpdate: _update,
      onVerticalDragEnd: _end,
      child: Transform.translate(
        offset: Offset(0, _dy),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: radius,
            boxShadow: const [
              BoxShadow(
                color: Color(0x730A0418),
                offset: Offset(0, -18),
                blurRadius: 33.8,
                spreadRadius: -18,
              ),
            ],
          ),
          child: ClipRRect(borderRadius: radius, child: widget.child),
        ),
      ),
    );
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
class ListeningFullPlayer extends StatefulWidget {
  const ListeningFullPlayer({super.key});

  @override
  State<ListeningFullPlayer> createState() => _ListeningFullPlayerState();
}

class _ListeningFullPlayerState extends State<ListeningFullPlayer>
    with SingleTickerProviderStateMixin {
  // `.player.enter>*{animation:plIn 520ms cubic-bezier(.16,1,.3,1)}`, the
  // four blocks 40ms apart, each rising 18px as it fades in.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 640),
  )..forward();

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Widget _rise(int i, Widget child) {
    final a = CurvedAnimation(
      parent: _enter,
      curve: Interval(
        i * 40 / 640,
        (i * 40 + 520) / 640,
        curve: const Cubic(.16, 1, .3, 1),
      ),
    );
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        child: child,
        builder:
            (_, child) => Transform.translate(
              offset: Offset(0, 18 * (1 - a.value)),
              child: child,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final (playingReciter, surah) = listeningNowPlaying(context);
    final reciter = playingReciter ?? audio.currentReciterDetail;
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
        20 +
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
              _rise(0, const _MinimiseHandle()),
              const SizedBox(height: 4),
              _rise(1, _ArtPanel(surah: surah, minHeight: art)),
              const SizedBox(height: 14),
              _rise(2, _ReciterLine(reciter: reciter, surah: surah)),
              const Spacer(),
              const SizedBox(height: 14),
              _rise(
                3,
                Column(
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: audio.waitingForNetwork,
                      builder:
                          (context, waiting, _) =>
                              waiting
                                  ? const _WaitingBar()
                                  : const SizedBox.shrink(),
                    ),
                    const _SeekBar(),
                    const SizedBox(height: 14),
                    const _Controls(),
                  ],
                ),
              ),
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
    // The bars pivot on their inner ends (`transform-origin: right/left
    // center`), so the point stays on the centre line.
    Widget bar(double angle, Alignment pivot) => Transform.rotate(
      angle: angle,
      alignment: pivot,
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
      // `.pl-chev{width:72px;height:36px;border-radius:18px}`,
      // `:active{background:var(--tint)}`, no ripple.
      child: SizedBox(
        height: 40,
        child: Center(
          child: InkWell(
            key: const Key('player_minimise'),
            borderRadius: BorderRadius.circular(18),
            splashFactory: NoSplash.splashFactory,
            highlightColor: c.tint7,
            onTap: () => Navigator.of(context).maybePop(),
            child: SizedBox(
              width: 72,
              height: 36,
              // Always LTR: each bar pivots on its inner end, and a mirrored
              // Row would swap them and turn the chevron upside down.
              child: Row(
                textDirection: TextDirection.ltr,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.translate(
                    offset: const Offset(2, 0),
                    child: bar(0.3, Alignment.centerRight),
                  ),
                  Transform.translate(
                    offset: const Offset(-2, 0),
                    child: bar(-0.3, Alignment.centerLeft),
                  ),
                ],
              ),
            ),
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
              height: 1.2,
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
              // `.pl-q:active{transform:scale(.985)}`, no ripple.
              child: ListeningPressScale(
                key: const Key('player_change_reciter'),
                scale: 0.985,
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
                                      height: 1.25,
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
          if (state != SurahDownloadState.downloaded) ...[
            // `.pl-q-a{gap:12px}`
            const SizedBox(width: 12),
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
              // As the surah rows: the ✕ in the ring cancels.
              onCancel: () {
                context.listening.cancelDownload(context, reciter, surah.id);
                showListeningToast(
                  context,
                  context.ls.downloadCancelled(surah.name ?? surahTitle(surah)),
                );
              },
            ),
          ],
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
    required this.onCancel,
  });

  final SurahDownloadState state;
  final double progress;
  final VoidCallback onPressed;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final busy = state == SurahDownloadState.downloading;
    return Semantics(
      button: true,
      label: busy ? context.ls.cancelDownload : context.ls.download,
      value: busy ? '${(progress * 100).round()}%' : null,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('player_download'),
        onTap: busy ? onCancel : onPressed,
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
                        child: Icon(
                          ListeningIcons.close,
                          size: 8,
                          color: c.accent,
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

/// The seek track: 4px for both parts (no thicker played part) and the
/// full width, as the prototype's range input.
class _FlatTrackShape extends RoundedRectSliderTrackShape {
  const _FlatTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final h = sliderTheme.trackHeight ?? 4;
    return Rect.fromLTWH(
      offset.dx,
      offset.dy + (parentBox.size.height - h) / 2,
      parentBox.size.width,
      h,
    );
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) => super.paint(
    context,
    offset,
    parentBox: parentBox,
    sliderTheme: sliderTheme,
    enableAnimation: enableAnimation,
    textDirection: textDirection,
    thumbCenter: thumbCenter,
    secondaryOffset: secondaryOffset,
    isDiscrete: isDiscrete,
    isEnabled: isEnabled,
    additionalActiveTrackHeight: 0,
  );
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
                trackShape: const _FlatTrackShape(),
              ),
              // `.seek input{height:20px}`, one 4px track edge to edge.
              child: SizedBox(
                height: 20,
                child: Slider(
                  key: const Key('player_seek'),
                  value: value,
                  max: max > 0 ? max : 1,
                  onChanged: max > 0 ? (v) => setState(() => _drag = v) : null,
                  // Let go of the dragged spot now, not when the seek ends:
                  // when the stream fails, Android never ends the seek, and
                  // the bar would stay there. The seek moves the position
                  // before the bar redraws.
                  onChangeEnd: (v) {
                    unawaited(
                      audio.audioPlayer.seek(Duration(milliseconds: v.round())),
                    );
                    setState(() => _drag = null);
                  },
                ),
              ),
            ),
            const SizedBox(height: 4),
            // Mirrored with the slider: elapsed sits where the fill starts
            // (on the right in RTL). Each time keeps its digits LTR, so the
            // minus stays in front.
            Row(
              children: [
                Text(
                  formatListeningTime(elapsed),
                  style: time,
                  textDirection: TextDirection.ltr,
                ),
                const Spacer(),
                Text(
                  '−${formatListeningTime(remaining.isNegative ? Duration.zero : remaining)}',
                  style: time,
                  textDirection: TextDirection.ltr,
                ),
              ],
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
    final surahName = (listeningNowPlaying(context).$2?.name ?? '').trim();
    final c = ListeningColors.of(context);
    final audio = context.watch<AudioPlayerProvider>();
    final player = audio.audioPlayer;
    final ls = context.ls;
    // Ends of the queue, whatever the repeat mode (`nextOf` doesn't wrap).
    final seq = player.sequenceState;
    final index = seq.currentIndex;
    final hasNext = index != null && index < seq.sequence.length - 1;
    final hasPrevious = index != null && index > 0;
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
      double? pressScale,
    }) => Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      // `.cb[disabled]{opacity:.3}`
      child: Opacity(
        opacity: onTap == null ? 0.3 : 1,
        child: Builder(
          builder: (context) {
            final face = Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                boxShadow: shadow,
              ),
              child: Center(child: child),
            );
            return pressScale != null
                ? ListeningPressScale(
                  key: key,
                  scale: pressScale,
                  onTap: onTap,
                  child: face,
                )
                : InkResponse(
                  key: key,
                  onTap: onTap,
                  radius: size / 2,
                  child: face,
                );
          },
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
          // The badge sits against the 48px button, not the icon.
          child: Stack(
            fit: StackFit.expand,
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
        // Past 5s it restarts the surah, so it is enabled then even on the
        // first one: follow the position across that mark.
        StreamBuilder<bool>(
          stream:
              player.positionStream
                  .map((p) => p > const Duration(seconds: 5))
                  .distinct(),
          initialData: player.position > const Duration(seconds: 5),
          builder: (context, snap) {
            final restarts = snap.data ?? false;
            return round(
              key: const Key('player_previous'),
              size: 52,
              label: ls.previousSurah,
              onTap:
                  hasPrevious || restarts
                      ? () {
                        if (player.position > const Duration(seconds: 5)) {
                          audio.restartCurrent();
                        } else {
                          audio.seekToPreviousSafe();
                        }
                      }
                      : null,
              child: Transform.flip(
                flipX: rtl,
                child: Icon(ListeningIcons.previous, size: 26, color: c.ink),
              ),
            );
          },
        ),
        StreamBuilder<PlayerState>(
          stream: player.playerStateStream,
          initialData: player.playerState,
          builder: (context, snap) {
            final state = snap.data ?? player.playerState;
            final buffering = _isBuffering(state);
            final playing =
                state.playing &&
                state.processingState != ProcessingState.completed;
            return round(
              key: const Key('player_play_pause'),
              size: 56,
              fill: c.accent,
              // `.bigplay:active{transform:scale(.95)}`
              pressScale: 0.95,
              shadow: [
                BoxShadow(
                  color: c.accent,
                  offset: const Offset(0, 6),
                  // CSS blur 14.
                  blurRadius: 11.3,
                  spreadRadius: -10,
                ),
              ],
              label:
                  buffering
                      ? ls.loading
                      : playing
                      ? ls.pauseSurah(surahName)
                      : ls.playSurah(surahName),
              onTap: () => playing ? audio.pause() : audio.play(),
              child:
                  buffering
                      ? _Spinner(color: c.onAccent)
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
    final (reciter, surah) = listeningNowPlaying(context);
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
                // CSS blur 34 / 6.
                blurRadius: 28.6,
                spreadRadius: -16,
              ),
              BoxShadow(
                color: Color(0x591C182B),
                offset: Offset(0, 2),
                blurRadius: 4.33,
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
                          final playing =
                              state.playing &&
                              state.processingState !=
                                  ProcessingState.completed;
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
                              const SizedBox(width: 8),
                              // Playing: Previous and Next around Play, dimmed
                              // at the ends of the queue. Paused: Close.
                              if (playing) ...[
                                _MiniSkip(player: player, audio: audio),
                                const SizedBox(width: 2),
                              ],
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
                              const SizedBox(width: 2),
                              if (playing)
                                _MiniSkip(
                                  player: player,
                                  audio: audio,
                                  next: true,
                                )
                              else
                                Semantics(
                                  button: true,
                                  label: ls.closePlayer,
                                  excludeSemantics: true,
                                  child: InkResponse(
                                    key: const Key('mini_end_button'),
                                    radius: 22,
                                    onTap: audio.disposePlayer,
                                    child: const SizedBox.square(
                                      dimension: 40,
                                      child: Icon(
                                        ListeningIcons.close,
                                        size: 14,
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

/// Play / pause in the Quran Reading player's style: a 40px white disc with
/// a purple glyph inside a 48px ring (stroke 2.5, round caps, 18% track).
/// The ring shows the surah's progress, playing or paused; while loading it
/// spins.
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
  static const _ring = Colors.white;
  static final _track = Colors.white.withValues(alpha: 0.18);
  static const _stroke = 2.5;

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
              if (buffering)
                SizedBox.square(
                  dimension: 48,
                  child: CircularProgressIndicator(
                    strokeWidth: _stroke,
                    strokeCap: StrokeCap.round,
                    color: _ring,
                    backgroundColor: _track,
                  ),
                )
              else
                Transform.flip(
                  flipX: rtl,
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<double>(
                      valueListenable: context.listening.progress,
                      builder:
                          (_, value, __) => CustomPaint(
                            key: const Key('mini_progress_ring'),
                            size: const Size.square(48),
                            painter: ProgressRingPainter(
                              progress: value,
                              color: _ring,
                              trackColor: _track,
                              strokeWidth: _stroke,
                            ),
                          ),
                    ),
                  ),
                ),
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: Icon(
                  playing ? ListeningIcons.pause : ListeningIcons.play,
                  size: 16,
                  color: _purple,
                ),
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

  static final Path _star = () {
    const pts = [
      Offset(22, 6), Offset(26.7, 10.7), Offset(33.3, 10.7), //
      Offset(33.3, 17.3), Offset(38, 22), Offset(33.3, 26.7), //
      Offset(33.3, 33.3), Offset(26.7, 33.3), Offset(22, 38), //
      Offset(17.3, 33.3), Offset(10.7, 33.3), Offset(10.7, 26.7), //
      Offset(6, 22), Offset(10.7, 17.3), Offset(10.7, 10.7), //
      Offset(17.3, 10.7),
    ];
    final p = Path()..addPolygon(pts, true);
    for (final (from, to) in const [
      (Offset(0, 0), Offset(10.7, 10.7)),
      (Offset(44, 0), Offset(33.3, 10.7)),
      (Offset(0, 44), Offset(10.7, 33.3)),
      (Offset(44, 44), Offset(33.3, 33.3)),
    ]) {
      p
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }
    return p;
  }();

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
      // The prototype's mask: one 8-point star outline (`M22 6l4.7 4.7
      // h6.6v6.6L38 22…`) with short spokes from the tile corners to it
      // (`M0 0l10.7 10.7…`).
      canvas.drawPath(_star.shift(Offset(0, y)), paint);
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
        // `.ph{object-fit:cover}`: centre-cropped.
        alignment: Alignment.center,
      ),
    ),
  );
}

/// `.bigplay .spin`: a 20px three-quarter ring (2.5px) turning once every
/// 0.9s, linear.
class _Spinner extends StatefulWidget {
  const _Spinner({required this.color});
  final Color color;

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: CustomPaint(
      size: const Size.square(20),
      painter: _ArcPainter(widget.color),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.5;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    // The top quarter is clear (`border-top-color: transparent`).
    canvas.drawArc(
      rect,
      -math.pi / 4,
      math.pi * 1.5,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

/// The mini player's Previous / Next: 40px, white, at 30% when there is
/// nothing to go to (queue start or end; Previous also restarts the surah
/// past 5s, as in the full player).
class _MiniSkip extends StatelessWidget {
  const _MiniSkip({
    required this.player,
    required this.audio,
    this.next = false,
  });

  final AudioPlayer player;
  final AudioPlayerProvider audio;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return StreamBuilder<bool>(
      stream:
          next
              ? player.sequenceStateStream.map((_) => _hasNext()).distinct()
              : player.positionStream.map((_) => _hasPrevious()).distinct(),
      initialData: next ? _hasNext() : _hasPrevious(),
      builder: (context, snap) {
        final enabled = snap.data ?? false;
        final VoidCallback? onTap =
            !enabled
                ? null
                : next
                ? audio.seekToNextSafe
                : () {
                  if (player.position > const Duration(seconds: 5)) {
                    audio.restartCurrent();
                  } else {
                    audio.seekToPreviousSafe();
                  }
                };
        return Semantics(
          button: true,
          enabled: enabled,
          label: next ? ls.nextSurah : ls.previousSurah,
          excludeSemantics: true,
          // A dimmed button still takes the tap, so it doesn't fall through
          // to the card and open the full player.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? null : () {},
            child: Opacity(
              opacity: enabled ? 1 : 0.3,
              child: InkResponse(
                key: Key(next ? 'mini_end_button' : 'mini_previous'),
                radius: 20,
                onTap: onTap,
                child: SizedBox.square(
                  dimension: 40,
                  child: Transform.flip(
                    flipX: rtl,
                    child: Icon(
                      next ? ListeningIcons.next : ListeningIcons.previous,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  bool _hasNext() {
    final seq = player.sequenceState;
    final i = seq.currentIndex;
    return i != null && i < seq.sequence.length - 1;
  }

  bool _hasPrevious() {
    final i = player.sequenceState.currentIndex;
    return (i != null && i > 0) || player.position > const Duration(seconds: 5);
  }
}
