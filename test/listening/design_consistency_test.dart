import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/design/glass.dart';
import 'package:mawaqit_quran_listening/src/ui/design/listening_icons.dart';
import 'package:mawaqit_quran_listening/src/ui/design/listening_tokens.dart';
import 'package:mawaqit_quran_listening/src/ui/design/progress_play_button.dart';

import '_harness.dart';

void main() {
  late ListeningTestEnv env;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
  });

  tearDown(() => env.tearDown());

  double fadeOpacity(WidgetTester tester) =>
      tester
          .widget<AnimatedOpacity>(find.byKey(const Key('glass_top_bar_fade')))
          .opacity;

  testWidgets('the home top bar fades only over scrolled content', (
    tester,
  ) async {
    await tester.pumpWidget(env.app(const ListeningHome()));
    await settle(tester);
    expect(fadeOpacity(tester), 0, reason: 'the app background shows');

    await tester.drag(
      find.byKey(const Key('listening_home_list')),
      const Offset(0, -200),
    );
    await settle(tester);
    expect(fadeOpacity(tester), 1);

    await tester.drag(
      find.byKey(const Key('listening_home_list')),
      const Offset(0, 400),
    );
    await settle(tester);
    expect(fadeOpacity(tester), 0);
  });

  testWidgets('Downloads and All reciters leave the background alone', (
    tester,
  ) async {
    await tester.pumpWidget(env.app(const DownloadsScreen()));
    await settle(tester);
    expect(find.byType(ListeningTopFade), findsNothing);
    await tester.pumpWidget(env.app(const RecitersIndexScreen()));
    await settle(tester);
    expect(find.byType(ListeningTopFade), findsNothing);
  });

  testWidgets('a host mode switch sits in a 48px row at the safe area top', (
    tester,
  ) async {
    const switchKey = Key('host_switch');
    await tester.pumpWidget(
      env.app(
        const ListeningHome(
          modeSwitch: SizedBox(key: switchKey, width: 132, height: 48),
        ),
      ),
    );
    await settle(tester);
    expect(tester.getRect(find.byKey(switchKey)).top, 0);
    final search = tester.getRect(
      find.byKey(const Key('listening_home_search')),
    );
    expect(search.center.dy, 24);
  });

  testWidgets('the mini player ring shows progress while paused', (
    tester,
  ) async {
    env.audio
      ..playingRecitor = env.reciters.reciters.first
      ..playingChapter = fakeSurahs()[35];
    env.controller.progress.value = 0.4;
    await tester.pumpWidget(env.app(const Align(child: ListeningMiniPlayer())));
    await settle(tester);
    final ring = tester.widget<CustomPaint>(
      find.byKey(const Key('mini_progress_ring')),
    );
    final painter = ring.painter! as ProgressRingPainter;
    expect(painter.progress, 0.4);
    expect(painter.strokeWidth, 2.5);
    expect(
      tester.getSize(find.byKey(const Key('mini_progress_ring'))),
      const Size.square(48),
    );
  });

  testWidgets('the favourite heart is at the app\'s list icon size', (
    tester,
  ) async {
    await tester.pumpWidget(env.app(const RecitersIndexScreen()));
    await settle(tester);
    final heart = find.descendant(
      of: find.byKey(const Key('favourite_1')).first,
      matching: find.byType(Icon),
    );
    expect(tester.widget<Icon>(heart).size, 22);
  });

  testWidgets('reciter page: 40px glass back and heart, purple heart', (
    tester,
  ) async {
    final group = env.controller
        .groups(env.reciters.reciters)
        .firstWhere((g) => g.primary.id == 1);
    await tester.pumpWidget(env.app(ReciterPage(group: group)));
    await settle(tester);

    Finder glassIn(Finder of) =>
        find.descendant(of: of, matching: find.byType(GlassSurface)).first;
    final back = find.byKey(const Key('listening_screen_back'));
    final fav = find.byKey(Key('favourite_${group.mainReciterId}'));
    expect(tester.getSize(glassIn(back)), const Size.square(40));
    expect(tester.getSize(glassIn(fav)), const Size.square(40));

    Icon heart() => tester.widget<Icon>(
      find.descendant(of: fav, matching: find.byType(Icon)),
    );
    final accent = ListeningColors.of(tester.element(fav)).accent;
    expect(heart().icon, ListeningIcons.favouriteOutline);
    expect(heart().color, accent);
    await tester.tap(fav);
    await settle(tester);
    expect(heart().icon, ListeningIcons.favourite);
    expect(heart().color, accent);
    expect(glassIn(fav), findsOneWidget, reason: 'no accent disc');
  });
}
