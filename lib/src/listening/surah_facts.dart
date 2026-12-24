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

/// A reciter name or query, as the prototype's `norm()` reads it: words in
/// lower case without accents, Arabic diacritics or punctuation, a Latin
/// article written apart ("Al-", "As ", "El-"...) dropped, and the alef forms
/// written as a plain alef, and "Abdel", "Abdal", "Abd al-" as "Abdul".
List<String> _searchWords(String text) {
  final words = <String>[];
  final parts = text
      .replaceAll(RegExp('[آأإ]'), 'ا')
      .split(RegExp(r"[\s\-_'’`.,]+"));
  for (final part in parts) {
    var w = foldForSearch(part);
    if (w.isEmpty) continue;
    if (_articles.contains(w)) {
      // "Abd Al-Basit" reads "Abdul Basit".
      if (words.isNotEmpty && words.last == 'abd') words.last = 'abdul';
      continue;
    }
    // Abdel / Abdal / Abdul, and Abdessamad / Abdurrahman (the "l" sounds
    // as the next letter), are one name spelt many ways.
    words.add(
      w
          .replaceFirst(RegExp('^abd[aeiou]l'), 'abdul')
          .replaceFirstMapped(
            RegExp(r'^abd[aeiou]([tdszrn])\1'),
            (m) => 'abdul${m[1]}',
          ),
    );
  }
  return words;
}

const _articles = {'al', 'el', 'ash', 'as', 'ad', 'an', 'ar'};

/// The prototype's spelling skeleton: e/i/y count as one letter, o/u as
/// another, and doubled letters as one. "Alafasy", "Alafasi" and
/// "Al-Afassi" all read "alafasi".
String _skeleton(String s) => s
    .replaceAll(RegExp('[eyi]+'), 'i')
    .replaceAll(RegExp('[ou]+'), 'u')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

/// The words with an attached "Al"/"El" dropped ("Alafasi" -> "afasi"), so
/// "Al Afasy" and "Alafasy" meet "Al-Afasi" and "Alafasi"; null if none.
List<String>? _withoutAttachedArticles(List<String> words) {
  bool attached(String w) =>
      w.length > 4 && (w.startsWith('al') || w.startsWith('el'));
  if (!words.any(attached)) return null;
  return [for (final w in words) attached(w) ? w.substring(2) : w];
}

/// How well a name matches: 0 when the query is whole words of it, 1 when
/// it starts a word (and may run on over the next ones), 2 when it is inside
/// one word, null when it isn't there.
int? _matchRank(List<String> words, String q, String Function(String) form) {
  final joined = form(words.join());
  final starts = <int>[];
  final ends = <int>[];
  for (var i = 0; i < words.length; i++) {
    starts.add(form(words.take(i).join()).length);
    ends.add(form(words.take(i + 1).join()).length);
  }
  // Inside one word: a match that starts mid-word may not run on into the
  // next ("Yousef Shoaey" doesn't contain "fs").
  bool insideOneWord(int at) {
    for (var w = 0; w < words.length; w++) {
      if (starts[w] < at && at + q.length <= ends[w]) return true;
    }
    return false;
  }

  int? best;
  for (var i = joined.indexOf(q); i >= 0; i = joined.indexOf(q, i + 1)) {
    final int rank;
    if (starts.contains(i)) {
      rank = ends.contains(i + q.length) ? 0 : 1;
    } else if (insideOneWord(i)) {
      rank = 2;
    } else {
      continue;
    }
    if (best == null || rank < best) best = rank;
    if (best == 0) break;
  }
  return best;
}

/// Reciter search, as in the prototype: case, accents, Arabic diacritics,
/// punctuation and "Al-" are ignored. When no name contains the query,
/// names with the same spelling skeleton match instead, so "Alafasy" finds
/// "Alafasi". Whole-word matches come first, then word starts, then matches
/// inside a word; ties keep the order of [items]. An empty query returns
/// [items] as they are.
List<T> searchReciters<T>(
  List<T> items,
  String query,
  Iterable<String> Function(T item) namesOf,
) {
  final qWords = _searchWords(query);
  final q = qWords.join();
  if (q.isEmpty) return items;
  final qBare = _withoutAttachedArticles(qWords)?.join() ?? q;

  List<T> ranked(String Function(String) form) {
    final fq = form(q);
    final fqBare = form(qBare);
    final hits = <(int, int, T)>[];
    for (var i = 0; i < items.length; i++) {
      int? rank;
      void keep(int? r) {
        if (r != null && (rank == null || r < rank!)) rank = r;
      }

      for (final name in namesOf(items[i])) {
        final words = _searchWords(name);
        keep(_matchRank(words, fq, form));
        // Both sides without an attached "Al": "Alafasy" meets "Al-Afasi".
        final bare = _withoutAttachedArticles(words) ?? words;
        keep(_matchRank(bare, fqBare, form));
      }
      if (rank case final r?) hits.add((r, i, items[i]));
    }
    hits.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [for (final h in hits) h.$3];
  }

  final exact = ranked((s) => s);
  return exact.isNotEmpty ? exact : ranked(_skeleton);
}

/// Sort key for A–Z lists: the name without a leading "Al-" or "El-".
String reciterSortKey(String name) =>
    name
        .trim()
        .replaceFirst(RegExp(r'^(al|el)[\s\-]+', caseSensitive: false), '')
        .toLowerCase();
