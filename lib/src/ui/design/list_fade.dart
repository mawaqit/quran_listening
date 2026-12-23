import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// How far below its top edge a scrolled list fades: as far as the home's
/// [ListeningTopFade] runs below the top bar.
const double listeningListFade = 18;

/// The mask of a list's top edge, [scrolled] past its start: nothing at rest,
/// then more of the fade with the scroll, so it doesn't pop in.
Shader listeningListFadeShader(Rect rect, double scrolled) {
  final amount = (scrolled / listeningListFade).clamp(0.0, 1.0);
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Colors.white.withValues(alpha: 1 - amount), Colors.white],
    stops: [
      0,
      rect.height <= 0 ? 1 : (listeningListFade / rect.height).clamp(0.0, 1.0),
    ],
  ).createShader(rect);
}

/// Fades the top of the vertical list in [child] once it is scrolled, over
/// whatever is behind it.
class ListeningListFade extends StatefulWidget {
  const ListeningListFade({super.key, required this.child});
  final Widget child;

  @override
  State<ListeningListFade> createState() => _ListeningListFadeState();
}

class _ListeningListFadeState extends State<ListeningListFade> {
  double _scrolled = 0;

  bool _follow(ScrollMetrics metrics, int depth) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    final scrolled = metrics.extentBefore.clamp(0.0, listeningListFade);
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    return false;
  }

  @override
  Widget build(BuildContext context) =>
  // The metrics change without a scroll when a search shortens the list.
  NotificationListener<ScrollMetricsNotification>(
    onNotification: (n) => _follow(n.metrics, n.depth),
    child: NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) => _follow(n.metrics, n.depth),
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => listeningListFadeShader(rect, _scrolled),
        child: widget.child,
      ),
    ),
  );
}

/// [ListeningListFade] for a sliver under pinned headers: its rows fade out
/// and end below them, instead of showing around them.
class SliverFadeUnderPinned extends SingleChildRenderObjectWidget {
  const SliverFadeUnderPinned({super.key, required Widget sliver})
    : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFadeUnderPinned();
}

class _RenderFadeUnderPinned extends RenderProxySliver {
  final _clip = LayerHandle<ClipRectLayer>();
  final _mask = LayerHandle<ShaderMaskLayer>();

  // Painting pushes a mask layer.
  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    // What has scrolled under the pinned headers.
    final overlap = constraints.overlap;
    if (overlap <= 0 || !geometry!.visible) {
      _clip.layer = null;
      _mask.layer = null;
      super.paint(context, offset);
      return;
    }
    final bottom = geometry!.paintExtent;
    final shown = Rect.fromLTRB(
      0,
      overlap,
      constraints.crossAxisExtent,
      bottom > overlap ? bottom : overlap,
    );
    _clip.layer = context.pushClipRect(needsCompositing, offset, shown, (
      context,
      offset,
    ) {
      final mask =
          (_mask.layer ??= ShaderMaskLayer())
            ..shader = listeningListFadeShader(
              Offset.zero & shown.size,
              overlap,
            )
            ..maskRect = shown.shift(offset)
            ..blendMode = BlendMode.dstIn;
      context.pushLayer(mask, super.paint, offset);
    }, oldLayer: _clip.layer);
  }

  @override
  bool hitTest(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      mainAxisPosition >= constraints.overlap &&
      super.hitTest(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      );

  @override
  void dispose() {
    _clip.layer = null;
    _mask.layer = null;
    super.dispose();
  }
}
