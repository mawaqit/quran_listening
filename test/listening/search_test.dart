import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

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

  test('reciter search ignores al- prefixes and falls back to skeletons', () {
    expect(reciterNameMatches('Mishary Alafasy', 'alafasy'), isTrue);
    expect(reciterNameMatches('Mishary Alafasy', 'afasy'), isTrue);
    expect(reciterNameMatches('Mishary Alafasy', 'Afasi'), isFalse);
    expect(reciterNameMatches('Mishary Alafasy', 'Afasi', loose: true), isTrue);
    expect(reciterNameMatches('Saad Al-Ghamdi', 'ghamdi'), isTrue);
    expect(
      reciterNameMatches('Saad Al-Ghamdi', 'sudais', loose: true),
      isFalse,
    );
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
