import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/src/ui/components/mawaqit_dialog.dart';

/// mawaqit/mobile-app#3401: popup buttons follow the app's dialog text size,
/// and long content scrolls instead of overflowing.
void main() {
  Future<void> pump(WidgetTester tester, {String content = 'Message', double? bodySize = 15}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(dialogTheme: DialogThemeData(contentTextStyle: TextStyle(fontSize: bodySize))),
        home: Scaffold(
          body: MawaqitDialog(title: 'Title', content: content, cancelText: 'Cancel', okText: 'Download'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  TextStyle? styleOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style;

  testWidgets('buttons use the theme dialog text size', (tester) async {
    await pump(tester);

    expect(styleOf(tester, 'Message')?.fontSize, 15);
    expect(styleOf(tester, 'Cancel')?.fontSize, 15);
    expect(styleOf(tester, 'Download')?.fontSize, 15);
    expect(styleOf(tester, 'Cancel')?.color, Colors.grey);
  });

  testWidgets('buttons follow a bigger theme size', (tester) async {
    await pump(tester, bodySize: 16);

    expect(styleOf(tester, 'Cancel')?.fontSize, 16);
    expect(styleOf(tester, 'Download')?.fontSize, 16);
  });

  testWidgets('long content scrolls instead of overflowing', (tester) async {
    tester.view.physicalSize = const Size(390, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pump(tester, content: List.filled(60, 'This will download all surahs.').join(' '));

    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsWidgets);
    expect(find.text('Download'), findsOneWidget);
  });
}
