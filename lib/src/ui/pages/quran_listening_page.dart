import 'package:flutter/material.dart';

import '../design/listening_tokens.dart';
import '../listening/home.dart';
import '../listening/listening_shell.dart';
import '../listening/player.dart';

/// The Listening tab: the Listening home and the screens it opens, in their
/// own navigator, with the Player card floating at the bottom.
class QuranListeningPage extends StatelessWidget {
  const QuranListeningPage({
    super.key,
    this.listPadding,
    this.modeSwitch,
    this.miniPlayerBottom = ListeningTokens.miniPlayerAboveNavbar,
  });

  /// Kept for the host app's current call; the new screens pad themselves.
  final EdgeInsetsGeometry? listPadding;

  /// The host's Reading / Listening switch, shown in the home's top bar.
  final Widget? modeSwitch;

  /// Gap between the Player card and the bottom of this page (the navbar).
  final double miniPlayerBottom;

  @override
  Widget build(BuildContext context) {
    return ListeningShell(
      home: ListeningHome(
        modeSwitch: modeSwitch,
        bottomInset: ListeningTokens.miniPlayerHeight + miniPlayerBottom,
      ),
      overlay: Positioned(
        left: 0,
        right: 0,
        bottom: miniPlayerBottom,
        child: const ListeningMiniPlayer(),
      ),
    );
  }
}
