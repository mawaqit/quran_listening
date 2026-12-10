import 'package:flutter/material.dart';

import '../../listening/listening_controller.dart';

/// Hosts the Listening screens in their own navigator, inside the Listening
/// tab: pushing a reciter keeps the app's navbar and mode toggle in place.
/// System back pops this navigator first, then leaves the tab as before.
class ListeningShell extends StatefulWidget {
  const ListeningShell({super.key, required this.home, this.overlay});

  /// The first screen, usually the Listening home.
  final Widget home;

  /// Shown above every screen of the shell (the Player card), as a
  /// [Positioned] child of a [Stack].
  final Widget? overlay;

  /// The shell's navigator, for code outside it (e.g. the app's top bar).
  static NavigatorState? navigatorOf(BuildContext context) =>
      context
          .findAncestorStateOfType<_ListeningShellState>()
          ?._key
          .currentState;

  @override
  State<ListeningShell> createState() => _ListeningShellState();
}

class _ListeningShellState extends State<ListeningShell> {
  final _key = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ListeningScope(
      child: NavigatorPopHandler(
        onPopWithResult: (_) => _key.currentState?.maybePop(),
        child: Stack(
          children: [
            Navigator(
              key: _key,
              onGenerateInitialRoutes:
                  (_, __) => [ListeningPageRoute(builder: (_) => widget.home)],
            ),
            // Above every screen of the shell, like the prototype's mini
            // player.
            if (widget.overlay != null) widget.overlay!,
          ],
        ),
      ),
    );
  }
}

/// Pushes [screen] inside the Listening shell.
Future<T?> pushListening<T>(BuildContext context, Widget screen) {
  return Navigator.of(
    context,
  ).push<T>(ListeningPageRoute<T>(builder: (_) => screen));
}

/// Route between Listening screens. The screens are see-through (the app's
/// background shows behind them), so a slide would show both at once: the
/// old screen fades out first, then the new one fades in, rising from 6%
/// towards its place (fade-through).
class ListeningPageRoute<T> extends PageRoute<T> {
  ListeningPageRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  static const _out = Interval(0, 0.35, curve: Curves.easeOut);
  static const _in = Interval(0.35, 1, curve: Curves.easeOutCubic);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // Leaving (another route is pushed over this one): fade out early.
    final leaving = ReverseAnimation(
      CurvedAnimation(parent: secondaryAnimation, curve: _out),
    );
    final entering = CurvedAnimation(
      parent: animation,
      curve: _in,
      reverseCurve: _in.flipped,
    );
    return FadeTransition(
      opacity: leaving,
      child: FadeTransition(
        opacity: entering,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset(rtl ? -0.06 : 0.06, 0),
            end: Offset.zero,
          ).animate(entering),
          child: child,
        ),
      ),
    );
  }
}
