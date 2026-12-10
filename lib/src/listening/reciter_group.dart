import '../models/reciter.dart';
import '../utils/listening_utils/surah_availability.dart';

/// One reciter with all their recitations (moshafs).
///
/// The API returns every recitation as its own [Reciter]; the redesign shows
/// one row per reciter and a recitation chip on their page.
class ReciterGroup {
  ReciterGroup(this.mainReciterId, List<Reciter> recitations)
    : recitations = List<Reciter>.unmodifiable(
        <Reciter>[...recitations]..sort(
          (a, b) => b.availableSurahCount.compareTo(a.availableSurahCount),
        ),
      );

  /// Null for recitations without a main reciter id; those stay alone.
  final int? mainReciterId;

  /// The most complete recitation first.
  final List<Reciter> recitations;

  Reciter get primary => recitations.first;
  String get name => primary.reciterName;
  bool get hasSeveralRecitations => recitations.length > 1;

  Reciter? recitationById(int id) =>
      recitations.where((r) => r.id == id).firstOrNull;
}

/// Groups [reciters] by main reciter, keeping the order in which each
/// reciter first appears.
List<ReciterGroup> groupRecitations(List<Reciter> reciters) {
  final byMain = <Object, List<Reciter>>{};
  for (final r in reciters) {
    // A recitation without a main id is its own group.
    final key = r.mainReciterId ?? 'solo:${r.id}';
    (byMain[key] ??= []).add(r);
  }
  return [
    for (final entry in byMain.entries)
      ReciterGroup(entry.key is int ? entry.key as int : null, entry.value),
  ];
}
