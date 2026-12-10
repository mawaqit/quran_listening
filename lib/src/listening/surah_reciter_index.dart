import '../models/reciter.dart';
import '../utils/listening_utils/surah_availability.dart';

/// Which recitations provide each surah, best first.
///
/// Feeds the "Can't find a surah?" card (avatar stack and counts), the
/// "Listen with another reciter" sheet, and picking the reciter to play a
/// surah the current one did not record.
///
/// Order: reciters in [popularMainReciterIds] first, in that order; then
/// complete recitations; then by name.
class SurahReciterIndex {
  SurahReciterIndex(
    List<Reciter> reciters, {
    List<int> popularMainReciterIds = const [],
  }) {
    final rank = {
      for (var i = 0; i < popularMainReciterIds.length; i++)
        popularMainReciterIds[i]: i,
    };
    int rankOf(Reciter r) => rank[r.mainReciterId] ?? rank.length;
    final sorted = [...reciters]..sort((a, b) {
      final byRank = rankOf(a).compareTo(rankOf(b));
      if (byRank != 0) return byRank;
      final byComplete = (a.hasMissingSurahs ? 1 : 0).compareTo(
        b.hasMissingSurahs ? 1 : 0,
      );
      if (byComplete != 0) return byComplete;
      return a.reciterName.toLowerCase().compareTo(b.reciterName.toLowerCase());
    });
    for (var id = 1; id <= kTotalQuranSurahs; id++) {
      _bySurah[id] = [
        for (final r in sorted)
          if (r.offersSurah(id)) r,
      ];
    }
  }

  final Map<int, List<Reciter>> _bySurah = {};

  /// Recitations that provide [surahId], best first.
  List<Reciter> recitersFor(int surahId) => _bySurah[surahId] ?? const [];

  /// Recitations that provide [surahId], leaving out [exceptReciterId]
  /// (and every recitation of the same main reciter, if given).
  List<Reciter> otherRecitersFor(
    int surahId, {
    required int exceptReciterId,
    int? exceptMainReciterId,
  }) =>
      recitersFor(surahId)
          .where(
            (r) =>
                r.id != exceptReciterId &&
                (exceptMainReciterId == null ||
                    r.mainReciterId != exceptMainReciterId),
          )
          .toList();

  /// The recitation to play [surahId] with when the user's one lacks it.
  Reciter? bestFor(int surahId, {int? exceptMainReciterId}) {
    for (final r in recitersFor(surahId)) {
      if (exceptMainReciterId == null ||
          r.mainReciterId != exceptMainReciterId) {
        return r;
      }
    }
    return null;
  }

  /// Distinct main reciters (photo ids) for the avatar stack of the surahs
  /// [reciter] is missing, best first.
  List<int> avatarIdsForMissing(Reciter reciter, {int limit = 3}) {
    final ids = <int>[];
    for (final surah in reciter.missingSurahIds) {
      for (final r in recitersFor(surah)) {
        final id = r.mainReciterId;
        if (id == null || id == reciter.mainReciterId || ids.contains(id)) {
          continue;
        }
        ids.add(id);
        if (ids.length == limit) return ids;
      }
    }
    return ids;
  }

  /// How many other main reciters cover at least one surah [reciter] lacks.
  int otherReciterCountForMissing(Reciter reciter) =>
      {
        for (final surah in reciter.missingSurahIds)
          for (final r in recitersFor(surah))
            if (r.mainReciterId != reciter.mainReciterId)
              r.mainReciterId ?? -r.id,
      }.length;
}
