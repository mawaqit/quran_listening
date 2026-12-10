import 'package:flutter/material.dart';

import 'listening_icons.dart';
import 'listening_tokens.dart';
import 'progress_play_button.dart';

enum SurahDownloadState { notDownloaded, downloading, downloaded }

/// Small tinted download circle: arrow, then a progress ring while
/// downloading (tap cancels), then nothing once the surah is saved.
class DownloadChip extends StatelessWidget {
  const DownloadChip({
    super.key,
    required this.state,
    required this.onDownload,
    required this.onCancel,
    required this.downloadLabel,
    required this.cancelLabel,
    this.progress = 0,
    this.size = ListeningTokens.downloadChip,
  });

  final SurahDownloadState state;

  /// 0..1 while [state] is downloading.
  final double progress;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final String downloadLabel;
  final String cancelLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (state == SurahDownloadState.downloaded) {
      return const SizedBox.shrink();
    }
    final colors = ListeningColors.of(context);
    final downloading = state == SurahDownloadState.downloading;
    return Semantics(
      button: true,
      label: downloading ? cancelLabel : downloadLabel,
      value: downloading ? '${(progress * 100).round()}%' : null,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: ListeningTokens.minTapTarget,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: downloading ? onCancel : onDownload,
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.tint7,
              ),
              child:
                  downloading
                      ? CustomPaint(
                        painter: ProgressRingPainter(
                          progress: progress,
                          color: colors.accent,
                          trackColor: colors.tint22,
                          strokeWidth: 2,
                        ),
                        child: Icon(
                          ListeningIcons.close,
                          size: size * 0.4,
                          color: colors.accent,
                        ),
                      )
                      : Icon(
                        ListeningIcons.download,
                        size: size * 0.55,
                        color: colors.accent,
                      ),
            ),
          ),
        ),
      ),
    );
  }
}
