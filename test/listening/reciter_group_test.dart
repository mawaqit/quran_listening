import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fixtures.dart';

void main() {
  test('groups recitations of one reciter, keeping first-seen order', () {
    final groups = groupRecitations([
      recitation(10, main: 1, name: 'Husary', surahs: [1, 2]),
      recitation(20, main: 2, name: 'Minshawi'),
      recitation(11, main: 1, name: 'Husary'),
    ]);
    expect(groups.map((g) => g.mainReciterId), [1, 2]);
    final husary = groups.first;
    expect(husary.hasSeveralRecitations, isTrue);
    expect(husary.primary.id, 11, reason: 'most complete recitation first');
    expect(husary.recitationById(10)!.availableSurahCount, 2);
    expect(groups.last.hasSeveralRecitations, isFalse);
  });

  test('recitations without a main id stay on their own', () {
    final a = Reciter(
      id: 7,
      mainReciterId: null,
      reciterName: 'A',
      mushaf: const [],
    );
    final b = Reciter(
      id: 8,
      mainReciterId: null,
      reciterName: 'B',
      mushaf: const [],
    );
    final groups = groupRecitations([a, b]);
    expect(groups, hasLength(2));
    expect(groups.first.mainReciterId, isNull);
  });
}
