import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart';

import '_fixtures.dart';
import '_harness.dart';

/// Rows fade out under the top of every Listening list once scrolled, instead
/// of being cut. Checked on the pixels drawn.
void main() {
  late ListeningTestEnv env;
  const screen = Size(390, 844);

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp(
      reciterList: [
        for (var i = 1; i <= 30; i++)
          recitation(i, name: 'R${i.toString().padLeft(2, '0')}'),
        recitation(31, name: 'P', surahs: [1]),
      ],
    );
    // The reciter's photo cache asks for a temporary folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => env.dir.path,
        );
  });

  tearDown(() => env.tearDown());

  void useScreen(WidgetTester tester) {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = screen;
    addTearDown(tester.view.reset);
  }

  /// The colours drawn down the middle of the screen, from [top].
  Future<List<int>> column(WidgetTester tester, double top) async {
    var node = tester.renderObject(find.byType(MaterialApp));
    while (!node.isRepaintBoundary) {
      node = node.parent!;
    }
    // ignore: invalid_use_of_protected_member
    final layer = node.layer! as OffsetLayer;
    late ByteData data;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & screen);
      data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      image.dispose();
    });
    return [
      for (var y = top.round(); y < top.round() + 18; y++)
        data.getUint32((y * screen.width.toInt() + 200) * 4),
    ];
  }

  /// Not faded at rest; scrolled, the 18px under [edge] turn gradually from
  /// the background to the row.
  Future<void> expectFades(
    WidgetTester tester, {
    required Finder list,
    required double Function() edge,
    required double scroll,
  }) async {
    final rest = await column(tester, edge());
    expect(rest.toSet().length, lessThanOrEqualTo(5), reason: 'at rest');

    // Whatever the rows' place, one of these has a row across the edge.
    var most = 0;
    await tester.drag(list, Offset(0, -scroll));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      final drawn = await column(tester, edge());
      if (drawn.toSet().length > most) most = drawn.toSet().length;
      await tester.drag(list, const Offset(0, -44));
      await settle(tester);
    }
    expect(most, greaterThanOrEqualTo(8), reason: 'scrolled');
  }

  Future<void> openSheet(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    await tester.pumpWidget(
      env.app(
        dark: true,
        Builder(
          builder:
              (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  final sheetList = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.byType(ListView),
  );

  testWidgets('reciter page', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(
      env.app(
        dark: true,
        ReciterPage(group: ReciterGroup(1, [env.reciters.reciters.first])),
      ),
    );
    await settle(tester);
    await expectFades(
      tester,
      list: find.byType(CustomScrollView),
      edge:
          () =>
              tester
                  .getRect(find.byKey(const Key('reciter_surah_search')))
                  .bottom,
      scroll: 500,
    );
  });

  testWidgets('All reciters', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(env.app(dark: true, const RecitersIndexScreen()));
    await settle(tester);
    final list = find.byType(CustomScrollView);
    await expectFades(
      tester,
      list: list,
      edge: () => tester.getRect(list).top,
      scroll: 400,
    );
  });

  testWidgets('Downloads', (tester) async {
    useScreen(tester);
    await tester.runAsync(() async {
      await ReciterHiveManager().recitationsBox.put(
        DownloadedRecitationPath,
        json.encode({
          '1': {for (var s = 1; s <= 30; s++) '$s': '/files/$s.mp3'},
        }),
      );
      await env.downloads.loadDownloadedRecitations();
    });
    await tester.pumpWidget(env.app(dark: true, const DownloadsScreen()));
    await settle(tester);
    final list = find.byType(ListView);
    await expectFades(
      tester,
      list: list,
      edge: () => tester.getRect(list).top,
      scroll: 400,
    );
  });

  testWidgets('Change reciter sheet', (tester) async {
    useScreen(tester);
    await openSheet(
      tester,
      (context) => showChangeReciterSheet(
        context,
        env.recitations.surahs.first,
        env.reciters.reciters.first,
      ),
    );
    await expectFades(
      tester,
      list: sheetList,
      edge: () => tester.getRect(sheetList).top,
      scroll: 400,
    );
  });

  testWidgets('Missing surahs sheet', (tester) async {
    useScreen(tester);
    await openSheet(
      tester,
      (context) => showMissingSurahsSheet(context, env.reciters.reciters.last),
    );
    await expectFades(
      tester,
      list: sheetList,
      edge: () => tester.getRect(sheetList).top,
      scroll: 400,
    );
  });
}
