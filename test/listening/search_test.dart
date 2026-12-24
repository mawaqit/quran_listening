import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_real_reciter_names.dart';

void main() {
  test('surah search: number, name in any language, accents ignored', () {
    final kahf = SurahModel(
      id: 18,
      name: 'Al-Kahf',
      frenchName: 'La Caverne',
      arabicName: 'الكَهف',
    );
    expect(surahMatches(kahf, '18'), isTrue);
    expect(surahMatches(kahf, '1'), isFalse);
    expect(surahMatches(kahf, 'kahf'), isTrue);
    expect(surahMatches(kahf, 'al kahf'), isTrue);
    expect(surahMatches(kahf, 'caverne'), isTrue);
    expect(surahMatches(kahf, 'الكهف'), isTrue);
    expect(surahMatches(kahf, 'baqara'), isFalse);
  });

  group('reciter search, real names', () {
    final en =
        kRealReciterNamesEn.values.toList()
          ..sort((a, b) => reciterSortKey(a).compareTo(reciterSortKey(b)));
    final ar = kRealReciterNamesAr.values.toList();
    List<String> search(List<String> names, String q) =>
        searchReciters(names, q, (n) => [n]);

    // Spellings people type -> the reciter that must come first.
    const firsts = {
      'Alafasy': 'Mishary Alafasi',
      'alafasi': 'Mishary Alafasi',
      'Al-Afasy': 'Mishary Alafasi',
      'Afasi': 'Mishary Alafasi',
      'afasy': 'Mishary Alafasi',
      'mishary': 'Mishary Alafasi',
      'Mishari Al Afasy': 'Mishary Alafasi',
      'Sudais': 'Abdulrahman Alsudaes',
      'Al-Sudais': 'Abdulrahman Alsudaes',
      'Shuraim': 'Saud Al-Shuraim',
      'Shuraym': 'Saud Al-Shuraim',
      'Husary': 'Mahmoud Khalil Al-Hussary',
      'Al Hussari': 'Mahmoud Khalil Al-Hussary',
      'Minshawi': 'Mohammed Siddiq Al-Minshawi',
      'Menshawy': 'Mohammed Siddiq Al-Minshawi',
      'Abdul Basit': 'Abdulbasit Abdulsamad',
      'Abdel Basset': 'Abdulbasit Abdulsamad',
      'Abd al-Basit': 'Abdulbasit Abdulsamad',
      'abdelbasit abdessamad': 'Abdulbasit Abdulsamad',
      'Ghamdi': 'Saad Al-Ghamdi',
      'Shatri': 'Shaik Abu Bakr Al Shatri',
      'Meaqli': 'Maher Al Meaqli',
      'maher': 'Maher Al Meaqli',
      'Nufais': 'Ahmad Al Nufais',
      'Tablaway': 'Mohammad Al-Tablaway',
    };
    for (final MapEntry(key: q, value: name) in firsts.entries) {
      test('"$q" puts $name first', () {
        expect(search(en, q).first, name);
      });
    }

    test('"Alafasy" finds only the Afasi spellings', () {
      final hits = search(en, 'Alafasy');
      expect(hits, ['Mishary Alafasi']);
      expect(hits, isNot(contains('Ahmad Al Nufais')));
      expect(hits, isNot(contains('Faisal Al-Hajry')));
      expect(hits, isNot(contains('Mahmoud Harfoush')));
    });

    test('"Dossary" finds the three Al-Dosari and nobody else', () {
      expect(search(en, 'Dossary'), hasLength(3));
      expect(search(en, 'Dossary'), everyElement(contains('osari')));
    });

    test('whole words first, then word starts, then inside a word', () {
      final hits = search(en, 'ali');
      final wholeWord = RegExp(
        r'(^|[\s\-])ali($|[\s\-])',
        caseSensitive: false,
      );
      final firstOther = hits.indexWhere((n) => !wholeWord.hasMatch(n));
      expect(firstOther, greaterThan(3));
      expect(hits.skip(firstOther).where(wholeWord.hasMatch), isEmpty);
      // A word start comes before a match inside a word.
      expect(
        hits.indexOf('Alijon Qori'),
        lessThan(hits.indexWhere((n) => n.startsWith('Khalid'))),
      );
    });

    test('a match never runs from inside one word into the next', () {
      expect(search(en, 'fs'), isNot(contains('Yousef Alshoaey')));
    });

    test('Arabic names: alef forms and diacritics ignored', () {
      expect(search(ar, 'العفاسي').first, 'مشاري العفاسي');
      expect(search(ar, 'عفاسي').first, 'مشاري العفاسي');
      expect(search(ar, 'السُّدَيس').first, contains('السديس'));
    });

    test('ties keep the list order; empty query keeps everything', () {
      expect(search(en, ''), same(en));
      expect(search(en, '   '), same(en));
      expect(search(en, 'zzqx'), isEmpty);
    });
  });

  test('A–Z key drops a leading Al- or El-', () {
    expect(reciterSortKey('Al-Sudais'), 'sudais');
    expect(reciterSortKey('El Minshawi'), 'minshawi');
    expect(reciterSortKey('Alafasy'), 'alafasy');
  });

  test('verse counts', () {
    expect(surahVerseCount(1), 7);
    expect(surahVerseCount(2), 286);
    expect(surahVerseCount(114), 6);
    expect(surahVerseCount(0), 0);
  });

  test('time format', () {
    expect(formatListeningTime(const Duration(seconds: 65)), '1:05');
    expect(
      formatListeningTime(const Duration(hours: 1, seconds: 3)),
      '1:00:03',
    );
  });
}
