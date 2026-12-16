import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/ui/listening/tiles.dart';

void main() {
  // Mishary Alafasi in the mp3quran data: the 6-surah Al-Duri moshaf comes
  // first, his complete Hafs one second. Each recitation carries both.
  final moshafs = [
    Mushaf(
      id: 124,
      name: "Rewayat AlDorai A'n Al-Kisa'ai - Murattal",
      server:
          'https://server8.mp3quran.net/afs/Rewayat-AlDorai-A-n-Al-Kisa-ai/',
      totalSurah: 6,
      surahsList: const ['1', '2', '3', '4', '5', '6'],
    ),
    Mushaf(
      id: 123,
      name: "Rewayat Hafs A'n Assem - Murattal",
      server: 'https://server8.mp3quran.net/afs/',
      totalSurah: 114,
      surahsList: List.generate(114, (i) => '${i + 1}'),
    ),
  ];
  Reciter recitation(int id, String style) => Reciter(
    id: id,
    mainReciterId: 123,
    reciterName: 'Mishary Alafasi',
    mushaf: moshafs,
    style: style,
  );

  test('each recitation is labelled with its own moshaf', () {
    final hafs = recitation(123, "Rewayat Hafs A'n Assem - Murattal");
    final duri = recitation(124, "Rewayat AlDorai A'n Al-Kisa'ai - Murattal");
    expect(recitationLongLabel(hafs), "Rewayat Hafs A'n Assem - Murattal");
    expect(recitationShortLabel(hafs), 'Hafs · Murattal');
    expect(
      recitationLongLabel(duri),
      "Rewayat AlDorai A'n Al-Kisa'ai - Murattal",
    );
    expect(recitationShortLabel(duri), 'AlDorai · Murattal');
  });

  test('without a matching moshaf the stored style is used', () {
    final saved = Reciter(
      id: 999,
      mainReciterId: 123,
      reciterName: 'Mishary Alafasi',
      mushaf: moshafs,
      style: "Rewayat Hafs A'n Assem - Murattal",
    );
    expect(recitationShortLabel(saved), 'Hafs · Murattal');
  });
}
