import 'package:flutter/material.dart';

import '../../listening/listening_strings.dart';
import '../design/glass.dart';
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
    this.onReadingSelected,
    this.miniPlayerBottom = ListeningTokens.miniPlayerAboveNavbar,
  });

  /// Kept for the host app's current call; the new screens pad themselves.
  final EdgeInsetsGeometry? listPadding;

  /// Replaces the Reading / Listening switch in the home's top bar.
  final Widget? modeSwitch;

  /// Switches the host to Reading. With it (and no [modeSwitch]) the home's
  /// top bar shows the design's Reading / Listening switch.
  final VoidCallback? onReadingSelected;

  /// Gap between the Player card and what covers the bottom of this page:
  /// the bottom padding of [MediaQuery], which holds a navbar the host draws
  /// over the page (`Scaffold.extendBody`) and the system inset.
  final double miniPlayerBottom;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + miniPlayerBottom;
    return ListeningShell(
      home: ListeningHome(
        modeSwitch:
            modeSwitch ??
            (onReadingSelected == null
                ? null
                : Builder(
                  builder:
                      (context) => ListeningModeSwitch(
                        onReading: onReadingSelected!,
                        readingLabel: context.ls.readQuran,
                        listeningLabel: context.ls.listenToQuran,
                      ),
                )),
        bottomInset: ListeningTokens.miniPlayerHeight + bottom,
      ),
      overlay: Positioned(
        left: 0,
        right: 0,
        bottom: bottom,
        child: const ListeningMiniPlayer(),
      ),
    );
  }
}
