import '../models/surah_model.dart';

/// Verses in each surah, index 0 = surah 1.
const List<int> kSurahVerseCounts = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, //
  111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, //
  54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, //
  49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, //
  44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, //
  26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, //
  6, 3, 5, 4, 5, 6,
];

int surahVerseCount(int surahId) =>
    surahId >= 1 && surahId <= kSurahVerseCounts.length
        ? kSurahVerseCounts[surahId - 1]
        : 0;

/// "18 - Al-Kahf": the surah's number and name in the app language.
String surahTitle(SurahModel s) => '${s.id} - ${(s.name ?? '').trim()}';

/// Lower-case letters and digits only, for search.
String foldForSearch(String input) {
  const accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ā': 'a', 'ã': 'a', //
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', //
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', //
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'ō': 'o', //
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', //
    'ç': 'c', 'ḥ': 'h', 'ṣ': 's', 'ṭ': 't', 'ḍ': 'd', 'ẓ': 'z',
  };
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    var ch = String.fromCharCode(rune);
    ch = accents[ch] ?? ch;
    // Arabic diacritics (harakat, tatweel) are dropped.
    if (rune >= 0x064B && rune <= 0x065F || rune == 0x0640 || rune == 0x0670) {
      continue;
    }
    if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(ch)) out.write(ch);
  }
  return out.toString();
}

/// Whether [surah] matches a search: its number, or its name in any of the
/// loaded languages, ignoring case, accents and punctuation.
bool surahMatches(SurahModel surah, String query) {
  final q = query.trim();
  if (q.isEmpty) return true;
  final number = int.tryParse(q);
  if (number != null) return surah.id == number;
  final f = foldForSearch(q);
  if (f.isEmpty) return false;
  return [
    surah.name,
    surah.englishName,
    surah.frenchName,
    surah.arabicName,
  ].any((n) => n != null && foldForSearch(n).contains(f));
}

const _articles = ['al', 'el', 'ash', 'as', 'ad', 'an', 'ar', 'at', 'az'];

String _withoutArticles(String name) => name
    .toLowerCase()
    .split(RegExp(r'[\s\-]+'))
    .map((w) {
      for (final a in _articles) {
        if (w.length > a.length + 2 && w.startsWith(a)) {
          // "alafasy" -> "afasy"; keeps short words like "ali" whole.
          return w.substring(a.length);
        }
        if (w == a) return '';
      }
      return w;
    })
    .join(' ');

String _skeleton(String folded) => folded
    .replaceAll(RegExp('[aeiouy]'), '')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

/// Reciter search: case, accents, Arabic diacritics, "al-" prefixes and
/// punctuation are ignored; when nothing matches that way, a consonant
/// skeleton match lets "Afasi" find "Alafasy".
bool reciterNameMatches(String name, String query, {bool loose = false}) {
  final q = foldForSearch(_withoutArticles(query));
  if (q.isEmpty) return true;
  final n = foldForSearch(_withoutArticles(name));
  if (n.contains(q) || foldForSearch(name).contains(foldForSearch(query))) {
    return true;
  }
  if (!loose) return false;
  final sq = _skeleton(q);
  return sq.length >= 2 && _skeleton(n).contains(sq);
}

/// Sort key for A–Z lists: the name without a leading "Al-" or "El-".
String reciterSortKey(String name) =>
    name
        .trim()
        .replaceFirst(RegExp(r'^(al|el)[\s\-]+', caseSensitive: false), '')
        .toLowerCase();
