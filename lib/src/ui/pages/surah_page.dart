import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../providers/player_screens_controller.dart';
import '../../providers/reciters_controller.dart';
import '../listening/actions.dart';
import '../listening/reciter_page.dart';

/// Reciter page for the reciter set in [PlayerScreensController].
///
/// Only kept so the host app's old reciter → surahs page view still builds;
/// the Listening tab now opens [ReciterPage] itself.
@Deprecated('Use QuranListeningPage, which opens ReciterPage itself.')
class SurahPage extends StatelessWidget {
  const SurahPage({super.key});

  @override
  Widget build(BuildContext context) {
    final reciter = context.watch<PlayerScreensController>().reciter;
    if (reciter == null) return const SizedBox.shrink();
    final groups = context.listening.groups(
      context.watch<RecitorsProvider>().reciters,
    );
    final group = groupOf(groups, reciter);
    if (group == null) return const SizedBox.shrink();
    return ListeningScope(
      child: ReciterPage(group: group, initialRecitation: reciter),
    );
  }
}
