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
                  (_, __) => [MaterialPageRoute(builder: (_) => widget.home)],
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
  ).push<T>(MaterialPageRoute(builder: (_) => screen));
}
