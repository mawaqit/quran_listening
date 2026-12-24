import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

void main() {
  const stored =
      '{"12":{"18":"/d/12/18.mp3","1":"/d/12/1.mp3"},"30":{"36":"/d/30/36.mp3"}}';

  test('reads the stored JSON', () {
    final index = DownloadsIndex.fromStoredJson(stored);
    expect(index.count, 3);
    expect(index.isDownloaded(reciterId: 12, surahId: 18), isTrue);
    expect(index.isDownloaded(reciterId: 12, surahId: 36), isFalse);
    expect(index.pathFor(reciterId: 30, surahId: 36), '/d/30/36.mp3');
    expect(index.forReciter(12).map((s) => s.surahId), [1, 18]);
    expect(index.countFor(99), 0);
    expect(index.reciterIds, containsAll([12, 30]));
  });

  test('hasAll decides whether Download all shows', () {
    final index = DownloadsIndex.fromStoredJson(stored);
    expect(index.hasAll(reciterId: 12, surahIds: [1, 18]), isTrue);
    expect(index.hasAll(reciterId: 12, surahIds: [1, 2, 18]), isFalse);
    expect(index.hasAll(reciterId: 99, surahIds: [1]), isFalse);
  });

  test('bad data gives an empty index instead of throwing', () {
    for (final raw in [
      null,
      '',
      'not json',
      '[]',
      '{"x":{"1":"p"}}',
      '{"1":{"y":"p","2":""}}',
      '{"1":"oops"}',
    ]) {
      expect(
        DownloadsIndex.fromStoredJson(raw).isEmpty,
        isTrue,
        reason: '$raw',
      );
    }
  });
}
