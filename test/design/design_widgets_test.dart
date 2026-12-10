import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/src/ui/design/design.dart';

Widget _host(
  Widget child, {
  TextDirection dir = TextDirection.ltr,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  theme: ThemeData(
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xff490094),
      brightness: brightness,
    ),
  ),
  home: Directionality(
    textDirection: dir,
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  group('ListeningColors', () {
    testWidgets('follow the prototype palette in light and dark', (
      tester,
    ) async {
      late ListeningColors light, dark;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (c) {
              light = ListeningColors.of(c);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (c) {
              dark = ListeningColors.of(c);
              return const SizedBox();
            },
          ),
          brightness: Brightness.dark,
        ),
      );
      // MaterialApp animates theme changes; read the settled theme.
      await tester.pumpAndSettle();
      expect(light.accent, const Color(0xFF490094));
      expect(dark.accent, const Color(0xFFB88EFF));
      expect(dark.ink, const Color(0xFFEEEAF6));
      expect(light.tint12.a, closeTo(0.12, 0.01));
      expect(dark.tint12.a, closeTo(0.14, 0.01));
      expect(light.tint22.a, closeTo(0.22, 0.01));
      expect(dark.tint22.a, closeTo(0.26, 0.01));
    });
  });

  group('GlassIconButton', () {
    testWidgets('has a 44px tap area around a smaller button', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          GlassIconButton(
            icon: ListeningIcons.search,
            size: ListeningTokens.headerIcon,
            semanticLabel: 'Search',
            onPressed: () => taps++,
          ),
        ),
      );
      final box = tester.getSize(find.byType(GlassIconButton));
      expect(box, const Size.square(ListeningTokens.minTapTarget));
      // A tap near the corner, outside the 34px circle, still counts.
      final topLeft = tester.getTopLeft(find.byType(GlassIconButton));
      await tester.tapAt(topLeft + const Offset(2, 2));
      expect(taps, 1);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
    });
  });

  group('ProgressPlayButton', () {
    testWidgets('progress ticks repaint only the ring', (tester) async {
      final progress = ValueNotifier(0.0);
      var parentBuilds = 0;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (_) {
              parentBuilds++;
              return ProgressPlayButton(
                isPlaying: true,
                progress: progress,
                onPressed: () {},
                semanticLabel: 'Pause',
              );
            },
          ),
        ),
      );
      expect(find.byIcon(ListeningIcons.pause), findsOneWidget);
      for (final p in [0.1, 0.5, 0.9]) {
        progress.value = p;
        await tester.pump();
      }
      expect(parentBuilds, 1);
      final painter =
          tester
              .widgetList<CustomPaint>(
                find.descendant(
                  of: find.byType(ProgressPlayButton),
                  matching: find.byType(CustomPaint),
                ),
              )
              .map((w) => w.painter)
              .whereType<ProgressRingPainter>()
              .single;
      expect(painter.progress, 0.9);
    });

    testWidgets('tap fires while progress is changing', (tester) async {
      final progress = ValueNotifier(0.0);
      var taps = 0;
      await tester.pumpWidget(
        _host(
          ProgressPlayButton(
            isPlaying: false,
            progress: progress,
            onPressed: () => taps++,
            semanticLabel: 'Play',
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ProgressPlayButton)),
      );
      progress.value = 0.5;
      await tester.pump();
      await gesture.up();
      expect(taps, 1);
    });
  });

  group('DownloadChip', () {
    Future<void> pump(
      WidgetTester t,
      SurahDownloadState s, {
      VoidCallback? onDownload,
      VoidCallback? onCancel,
    }) => t.pumpWidget(
      _host(
        DownloadChip(
          state: s,
          progress: 0.4,
          onDownload: onDownload ?? () {},
          onCancel: onCancel ?? () {},
          downloadLabel: 'Download',
          cancelLabel: 'Cancel download',
        ),
      ),
    );

    testWidgets('arrow starts a download', (tester) async {
      var started = false;
      await pump(
        tester,
        SurahDownloadState.notDownloaded,
        onDownload: () => started = true,
      );
      expect(find.byIcon(ListeningIcons.download), findsOneWidget);
      await tester.tap(find.byType(DownloadChip));
      expect(started, isTrue);
    });

    testWidgets('ring cancels while downloading', (tester) async {
      var cancelled = false;
      await pump(
        tester,
        SurahDownloadState.downloading,
        onCancel: () => cancelled = true,
      );
      expect(find.byIcon(ListeningIcons.close), findsOneWidget);
      expect(find.bySemanticsLabel('Cancel download'), findsOneWidget);
      await tester.tap(find.byType(DownloadChip));
      expect(cancelled, isTrue);
    });

    testWidgets('disappears once downloaded', (tester) async {
      await pump(tester, SurahDownloadState.downloaded);
      expect(find.byIcon(ListeningIcons.download), findsNothing);
      expect(tester.getSize(find.byType(DownloadChip)), Size.zero);
    });
  });

  group('ReciterAvatarStack', () {
    testWidgets('shows at most 3 photos and a +n bubble', (tester) async {
      await tester.pumpWidget(
        _host(const ReciterAvatarStack(mainReciterIds: [], total: 0)),
      );
      expect(find.byType(ReciterPhoto), findsNothing);

      await tester.pumpWidget(
        _host(
          const ReciterAvatarStack(mainReciterIds: [1, 2, 3, 4, 5], total: 12),
        ),
      );
      expect(find.byType(ReciterPhoto), findsNWidgets(3));
      expect(find.text('+9'), findsOneWidget);
    });

    testWidgets('no bubble when every reciter is shown', (tester) async {
      await tester.pumpWidget(
        _host(const ReciterAvatarStack(mainReciterIds: [1, 2], total: 2)),
      );
      expect(find.textContaining('+'), findsNothing);
    });

    testWidgets('puts the +n bubble at the end edge in RTL', (tester) async {
      await tester.pumpWidget(
        _host(
          const ReciterAvatarStack(mainReciterIds: [1, 2], total: 5),
          dir: TextDirection.rtl,
        ),
      );
      final stack = tester.getRect(find.byType(ReciterAvatarStack));
      final bubble = tester.getRect(find.text('+3'));
      expect(bubble.center.dx, lessThan(stack.center.dx));
    });
  });

  test('SurahGlyph uses the reading banner ligature', () {
    expect(SurahGlyph.ligatureFor(1), 'surah001');
    expect(SurahGlyph.ligatureFor(114), 'surah114');
  });

  testWidgets('GlassTopBar centres the title between leading and trailing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: GlassTopBar(
              leading: GlassIconButton(
                icon: ListeningIcons.back,
                semanticLabel: 'Back',
                onPressed: () {},
              ),
              title: const Text('Reciters'),
            ),
          ),
        ),
      ),
    );
    final title = tester.getCenter(find.text('Reciters'));
    expect(
      title.dx,
      closeTo(
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
        1,
      ),
    );
  });

  testWidgets('ListeningEmptyState shows title, message and action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        ListeningEmptyState(
          icon: ListeningIcons.search,
          title: 'No surah matches "zzz"',
          message: 'Try another name or number.',
          action: TextButton(onPressed: () {}, child: const Text('Clear')),
        ),
      ),
    );
    expect(find.text('No surah matches "zzz"'), findsOneWidget);
    expect(find.text('Try another name or number.'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);
  });
}
