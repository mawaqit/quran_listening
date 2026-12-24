import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fixtures.dart';

void main() {
  final partial = recitation(1, name: 'Partial', surahs: [1, 2, 36, 67]);
  final zed = recitation(2, name: 'Zed');
  final amir = recitation(3, name: 'Amir');
  final kahfOnly = recitation(4, name: 'Kahf only', surahs: [18]);
  final unknown = recitation(5, name: 'Unknown', surahs: []);
  final all = [partial, zed, amir, kahfOnly, unknown];

  test('missingSurahIds lists what a partial recitation lacks', () {
    expect(partial.missingSurahIds.length, 110);
    expect(partial.missingSurahIds.take(3), [3, 4, 5]);
    expect(zed.missingSurahIds, isEmpty);
    expect(unknown.missingSurahIds, isEmpty);
    expect(unknown.offersSurah(18), isTrue);
  });

  test('complete recitations come before partial ones, then by name', () {
    final index = SurahReciterIndex(all);
    expect(index.recitersFor(18).map((r) => r.reciterName), [
      'Amir',
      'Unknown',
      'Zed',
      'Kahf only',
    ]);
    expect(index.recitersFor(36).map((r) => r.id), [3, 5, 2, 1]);
  });

  test('popular reciters lead', () {
    final index = SurahReciterIndex(all, popularMainReciterIds: [4, 2]);
    expect(index.recitersFor(18).map((r) => r.id), [4, 2, 3, 5]);
    expect(index.bestFor(18)!.id, 4);
    expect(index.bestFor(18, exceptMainReciterId: 4)!.id, 2);
  });

  test('other reciters leave out the current one', () {
    final index = SurahReciterIndex(all);
    expect(index.otherRecitersFor(36, exceptReciterId: 1).map((r) => r.id), [
      3,
      5,
      2,
    ]);
  });

  test('avatar ids and count for the missing-surahs card', () {
    final index = SurahReciterIndex(all, popularMainReciterIds: [2]);
    expect(index.avatarIdsForMissing(partial), [2, 3, 5]);
    expect(index.avatarIdsForMissing(partial, limit: 2), [2, 3]);
    expect(index.otherReciterCountForMissing(partial), 4);
    expect(index.otherReciterCountForMissing(zed), 0);
  });
}
