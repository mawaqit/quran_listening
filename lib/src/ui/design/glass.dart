import 'dart:ui';

import 'package:flutter/material.dart';

import '../../extensions/theme_extension.dart';
import 'listening_tokens.dart';

/// Frosted surface: the page colour at 80% over a 10px blur.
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
    final fill = context.colorScheme.surface.withValues(
      alpha: ListeningTokens.glassOpacity,
    );
    final clipped = BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: ListeningTokens.glassBlur,
        sigmaY: ListeningTokens.glassBlur,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          shape: shape,
          borderRadius: shape == BoxShape.circle ? null : borderRadius,
        ),
        child: child,
      ),
    );
    return shape == BoxShape.circle
        ? ClipOval(child: clipped)
        : ClipRRect(borderRadius: borderRadius, child: clipped);
  }
}

/// Round clear-glass icon button: [size] visual inside a 44px tap area.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.size = ListeningTokens.glassButton,
    this.iconSize = 18,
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
                  color: context.colorScheme.onSurface,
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
/// The bar itself is transparent: only its buttons are glass, and a fade from
/// the page colour keeps text that scrolls underneath from clashing.
class GlassTopBar extends StatelessWidget {
  const GlassTopBar({
    super.key,
    this.leading,
    this.title,
    this.trailing = const [],
  });

  static const double barHeight = 56;

  /// Bar height including the status-bar inset.
  static double heightOf(BuildContext context) =>
      MediaQuery.paddingOf(context).top + barHeight;

  final Widget? leading;
  final Widget? title;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final surface = context.colorScheme.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [surface, surface.withValues(alpha: 0)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: barHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                if (leading != null) leading!,
                Expanded(
                  child:
                      title == null
                          ? const SizedBox()
                          : DefaultTextStyle.merge(
                            style: context.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            child: title!,
                          ),
                ),
                ...trailing,
                if (leading != null && trailing.isEmpty)
                  const SizedBox(width: ListeningTokens.minTapTarget),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
