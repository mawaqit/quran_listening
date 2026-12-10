import 'dart:ui';

import 'package:flutter/material.dart';

import 'listening_icons.dart';
import 'listening_tokens.dart';

/// Frosted glass: a light fill over a 10px blur, with an inner highlight,
/// a hairline edge and a soft drop shadow (prototype `fb-a` glass).
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.shape = BoxShape.rectangle,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final circle = shape == BoxShape.circle;
    final radius = circle ? null : borderRadius;
    final glass = BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: ListeningTokens.glassBlur,
        sigmaY: ListeningTokens.glassBlur,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.glassFill,
          shape: shape,
          borderRadius: radius,
          border: Border.all(color: c.glassEdge),
        ),
        // `box-shadow: inset 0 1px 0 var(--gl-line)`: a 1px highlight
        // along the top edge (clipped to the shape).
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            child,
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1,
              child: IgnorePointer(child: ColoredBox(color: c.glassLine)),
            ),
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: shape,
        borderRadius: radius,
        boxShadow: [c.glassShadow],
      ),
      child:
          circle
              ? ClipOval(child: glass)
              : ClipRRect(borderRadius: borderRadius, child: glass),
    );
  }
}

/// Round glass icon button: [size] visual inside a 44px tap area.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.size = ListeningTokens.glassButton,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final tap =
        size < ListeningTokens.minTapTarget
            ? ListeningTokens.minTapTarget
            : size;
    return Semantics(
      button: true,
      enabled: onPressed != null,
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
              child: GlassSurface(
                shape: BoxShape.circle,
                child: Icon(
                  icon,
                  size: iconSize,
                  color: ListeningColors.of(context).glassInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating top bar over a scrolling page. Put it last in a [Stack] above the
/// content and pad the content's top by [GlassTopBar.heightOf].
///
/// Three columns like the prototype (`1fr auto 1fr`): [leading] at the start,
/// [title] centred on the screen, [trailing] at the end. The bar itself is
/// clear; a fade from the page colour sits behind it so content scrolling
/// underneath doesn't clash with the buttons.
class GlassTopBar extends StatelessWidget {
  const GlassTopBar({
    super.key,
    this.leading,
    this.title,
    this.trailing = const [],
  });

  /// Padding 8 + 40px buttons + 10.
  static const double barHeight = 58;

  /// Where content starts under the bar (status bar + 62, as in the
  /// prototype).
  static double heightOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top + 62;

  final Widget? leading;
  final Widget? title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final bg = ListeningColors.of(context).bg;
    final top = MediaQuery.paddingOf(context).top;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The fade runs 18px below the bar and blurs what is under it.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: top + barHeight + 18,
          child: IgnorePointer(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback:
                  (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF000000), Color(0x00000000)],
                    stops: [0.55, 1],
                  ).createShader(rect),
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          bg.withValues(alpha: 0.88),
                          bg.withValues(alpha: 0.60),
                          bg.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          // 12px to the 40px buttons' edges; they sit centred in 44px tap
          // areas, hence 10.
          padding: EdgeInsets.fromLTRB(10, top + 8, 10, 10),
          child: SizedBox(
            height: ListeningTokens.glassButton,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: leading ?? const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 8),
                if (title != null)
                  DefaultTextStyle.merge(
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    child: title!,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: trailing,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The Reading / Listening switch of the prototype's top bar: a glass pill
/// with two 48×34 buttons; the selected one is filled with the accent.
class ListeningModeSwitch extends StatelessWidget {
  const ListeningModeSwitch({
    super.key,
    required this.onReading,
    required this.readingLabel,
    required this.listeningLabel,
    this.groupLabel,
  });

  /// Switches the host to its Reading surface.
  final VoidCallback onReading;
  final String readingLabel;
  final String listeningLabel;
  final String? groupLabel;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    Widget button(
      Key key,
      IconData icon,
      String label,
      bool selected,
      VoidCallback? onTap,
    ) {
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: ListeningTokens.medium,
            width: 48,
            height: 34,
            decoration: BoxDecoration(
              color: selected ? c.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              boxShadow:
                  selected
                      ? [
                        BoxShadow(
                          color: c.accent,
                          offset: const Offset(0, 6),
                          blurRadius: 14,
                          spreadRadius: -8,
                        ),
                      ]
                      : null,
            ),
            child: Icon(
              icon,
              size: 20,
              color: selected ? c.onAccent : c.glassInk,
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: groupLabel,
      child: GlassSurface(
        key: const Key('listening_mode_switch'),
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              button(
                const Key('listening_mode_reading'),
                ListeningIcons.quran,
                readingLabel,
                false,
                onReading,
              ),
              const SizedBox(width: 2),
              button(
                const Key('listening_mode_listening'),
                ListeningIcons.headphones,
                listeningLabel,
                true,
                null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
