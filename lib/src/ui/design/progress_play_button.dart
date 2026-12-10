import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'listening_icons.dart';
import 'listening_tokens.dart';

/// Play/pause button with a progress ring.
///
/// Only the ring listens to [progress] (0..1), so position ticks repaint the
/// ring and never rebuild the button or its parent; taps are not lost.
class ProgressPlayButton extends StatelessWidget {
  const ProgressPlayButton({
    super.key,
    required this.isPlaying,
    required this.progress,
    required this.onPressed,
    required this.semanticLabel,
    this.size = 40,
    this.color,
    this.trackColor,
    this.iconColor,
    this.isBuffering = false,
    this.discColor,
  });

  final bool isPlaying;
  final ValueListenable<double> progress;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final double size;
  final Color? color;
  final Color? trackColor;
  final Color? iconColor;
  final bool isBuffering;

  /// Fill of the disc inside the ring (none by default).
  final Color? discColor;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.onPrimary;
    final track = trackColor ?? accent.withValues(alpha: 0.25);
    final tap = math.max(size, ListeningTokens.minTapTarget);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: tap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Center(
            child: SizedBox.square(
              dimension: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: ValueListenableBuilder<double>(
                      valueListenable: progress,
                      builder:
                          (_, value, __) => CustomPaint(
                            painter: ProgressRingPainter(
                              progress: value,
                              color: accent,
                              trackColor: track,
                            ),
                          ),
                    ),
                  ),
                  if (discColor != null)
                    Padding(
                      padding: EdgeInsets.all(size * 0.1),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: discColor,
                        ),
                      ),
                    ),
                  Center(
                    child:
                        isBuffering
                            ? SizedBox.square(
                              dimension: size * 0.4,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: iconColor ?? accent,
                              ),
                            )
                            : Icon(
                              isPlaying
                                  ? ListeningIcons.pause
                                  : ListeningIcons.play,
                              size: size * 0.42,
                              color: iconColor ?? accent,
                            ),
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

/// Circular progress starting at 12 o'clock, clockwise (mirrored in RTL is
/// not wanted: a clock reads the same in both directions).
class ProgressRingPainter extends CustomPainter {
  ProgressRingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    this.strokeWidth = 2.5,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final paint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = trackColor);
    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (sweep > 0) {
      canvas.drawArc(rect, -math.pi / 2, sweep, false, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(ProgressRingPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth;
}
