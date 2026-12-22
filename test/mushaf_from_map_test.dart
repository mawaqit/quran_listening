import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

void main() {
  group('Mushaf.fromMap surahsList parsing', () {
    Map<String, dynamic> baseMap(Map<String, dynamic> extra) => {
      'id': 1,
      'name': 'Hafs',
      'server': 'https://example.com/',
      'surah_total': 114,
      ...extra,
    };

    test('returns empty list when both surah_list and surahs_list are null', () {
      final mushaf = Mushaf.fromMap(baseMap({}));
      expect(mushaf.surahsList, isEmpty);
    });

    test('returns empty list when surah_list is empty or whitespace', () {
      expect(Mushaf.fromMap(baseMap({'surah_list': ''})).surahsList, isEmpty);
      expect(Mushaf.fromMap(baseMap({'surah_list': '   '})).surahsList, isEmpty);
    });

    test('trims whitespace around comma-separated surah IDs', () {
      final mushaf = Mushaf.fromMap(baseMap({'surah_list': '1, 2, 36, '}));
      expect(mushaf.surahsList, equals(['1', '2', '36']));
    });

    test('parses iterable surahs_list when surah_list is null', () {
      final mushaf = Mushaf.fromMap(baseMap({'surahs_list': [1, ' 2 ']}));
      expect(mushaf.surahsList, equals(['1', '2']));
    });
  });
}
