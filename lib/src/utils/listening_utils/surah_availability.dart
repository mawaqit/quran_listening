import '../../models/reciter.dart';

/// Number of surahs in the Quran.
const int kTotalQuranSurahs = 114;

/// The audio source does not provide every surah for every recitation.
/// These helpers read [Reciter.surahsList] to tell which ones exist.
extension ReciterSurahAvailability on Reciter {
  /// Count of surahs this recitation provides.
  int get availableSurahCount => surahsList?.length ?? 0;

  /// True when the source gives a surah list and it is incomplete.
  /// An empty list means "unknown", so it is treated as complete.
  bool get hasMissingSurahs =>
      availableSurahCount > 0 && availableSurahCount < kTotalQuranSurahs;

  bool hasSurah(int surahId) =>
      surahsList?.contains(surahId.toString()) ?? false;
}

extension ReciterMissingSurahs on Reciter {
  /// True when [surahId] can be played with this recitation. An unknown
  /// (empty) list counts as complete, like [hasMissingSurahs].
  bool offersSurah(int surahId) =>
      availableSurahCount == 0 || hasSurah(surahId);

  /// Surah ids (1..114) this recitation does not provide, in order.
  List<int> get missingSurahIds {
    if (!hasMissingSurahs) return const [];
    final available = surahsList!.map(int.tryParse).whereType<int>().toSet();
    return [
      for (var id = 1; id <= kTotalQuranSurahs; id++)
        if (!available.contains(id)) id,
    ];
  }
}
