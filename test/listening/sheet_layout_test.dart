import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/common.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/sheets.dart';

import '_fixtures.dart';
import '_harness.dart';

/// The sheets' frame: at most 85% of the screen, lists down to the bottom
/// edge, and a handle like the full player's.
void main() {
  late ListeningTestEnv env;
  const screen = Size(390, 844);
  const homeBar = 34.0;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp(
      reciterList: [
        for (var i = 1; i <= 30; i++)
          recitation(i, name: 'Reciter ${i.toString().padLeft(2, '0')}'),
        recitation(31, name: 'Partial', surahs: [1]),
      ],
    );
  });

  tearDown(() => env.tearDown());

  Future<void> open(
    WidgetTester tester,
    void Function(BuildContext) show,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = screen
      ..padding = const FakeViewPadding(top: 47, bottom: homeBar)
      ..viewPadding = const FakeViewPadding(top: 47, bottom: homeBar);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      env.app(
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

  Future<void> openChangeReciter(WidgetTester tester) => open(
    tester,
    (context) => showChangeReciterSheet(
      context,
      env.recitations.surahs.first,
      env.reciters.reciters.first,
    ),
  );

  final list = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.byType(ListView),
  );

  void expectFrame(WidgetTester tester) {
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.height, moreOrLessEquals(screen.height * .85, epsilon: 1));
    expect(sheet.bottom, screen.height);
    expect(tester.getRect(list).bottom, screen.height);
  }

  /// The last row stops above [bottom].
  Future<void> expectLastRowAbove(
    WidgetTester tester,
    Finder row,
    double bottom,
  ) async {
    await tester.drag(list, const Offset(0, -20000));
    await settle(tester);
    expect(tester.getRect(row).bottom, lessThan(bottom));
  }

  testWidgets('change reciter: 85% high, the list reaches the edge', (
    tester,
  ) async {
    await openChangeReciter(tester);
    expectFrame(tester);
    await expectLastRowAbove(
      tester,
      find.byKey(const Key('other_reciter_30')),
      screen.height - homeBar,
    );
  });

  testWidgets('missing surahs: 85% high, the list reaches the edge', (
    tester,
  ) async {
    await open(
      tester,
      (context) => showMissingSurahsSheet(context, env.reciters.reciters.last),
    );
    expectFrame(tester);
  });

  testWidgets('searching keeps the keyboard, the height and the last row', (
    tester,
  ) async {
    await openChangeReciter(tester);
    await tester.tap(find.byType(TextField).last);
    await settle(tester);
    tester.view
      ..viewInsets = const FakeViewPadding(bottom: 300)
      ..padding = const FakeViewPadding(top: 47);
    // As typed on the keyboard, which closes when the field is rebuilt.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'R',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expectFrame(tester);
    await expectLastRowAbove(
      tester,
      find.byKey(const Key('other_reciter_30')),
      screen.height - 300,
    );
  });

  testWidgets('a short sheet fits its content, clear of the edge', (
    tester,
  ) async {
    await open(
      tester,
      (context) => showDownloadAllConfirm(context, count: 3, reciterName: 'R'),
    );
    final sheet = tester.getRect(find.byType(BottomSheet));
    expect(sheet.height, lessThan(screen.height * .6));
    final button = tester.getRect(find.byType(ListeningPrimaryButton).last);
    expect(button.bottom, lessThanOrEqualTo(screen.height - homeBar - 8));
  });

  testWidgets("the handle has the full player's weight and colour", (
    tester,
  ) async {
    await openChangeReciter(tester);
    final handle = tester.widget<Container>(
      find.descendant(
        of: find.byType(ListeningGrabHandle),
        matching: find.byType(Container),
      ),
    );
    expect(handle.constraints!.maxHeight, 5);
    expect(
      (handle.decoration! as BoxDecoration).color,
      ListeningColors.of(
        tester.element(find.byType(ListeningGrabHandle)),
      ).ink3.withValues(alpha: .95),
    );
  });
}
