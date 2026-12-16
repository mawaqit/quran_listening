import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_mobile_i18n/gen_l10n/app_localizations.dart';
import 'package:mawaqit_quran_listening/src/listening/listening_strings.dart';

ListeningStrings _ls(String locale) =>
    ListeningStrings(lookupAppLocalizations(Locale(locale)));

void main() {
  test('reads the translations, not English constants', () {
    expect(_ls('en').downloads, 'Downloads');
    expect(_ls('ar').downloads, 'التنزيلات');
    expect(_ls('es').downloads, 'Descargas');
    expect(_ls('ku').downloads, isNot('Downloads'));
    expect(_ls('ur').downloads, isNot('Downloads'));
  });

  test('counts use the language\'s plural forms', () {
    expect(_ls('en').recitersCount(1), '1 reciter');
    expect(_ls('en').recitersCount(5), '5 reciters');
    expect(_ls('ar').recitersCount(2), 'قارئان');
    expect(_ls('ru').recitersCount(21), '21 чтец');
    expect(_ls('ru').recitersCount(5), '5 чтецов');
  });

  test('placeholders are filled in', () {
    expect(
      _ls('en').downloadAllBody(3, 'Mishary Alafasy'),
      '3 surahs by Mishary Alafasy will be saved for offline listening.',
    );
    expect(
      _ls('en').bulkStopped(2, 7),
      'Stopped at 2/7. Downloaded surahs stay.',
    );
    expect(_ls('fr').noReciterMatches('xyz'), contains('xyz'));
  });
}
