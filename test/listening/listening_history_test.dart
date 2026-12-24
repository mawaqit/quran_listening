import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

void main() {
  late Directory dir;
  late Box box;
  var now = DateTime(2026, 12, 10, 8);
  DateTime clock() => now;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('history_test');
    Hive.init(dir.path);
    box = await Hive.openBox('h${DateTime.now().microsecondsSinceEpoch}');
    now = DateTime(2026, 12, 10, 8);
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> play(
    ListeningHistory h,
    int reciter,
    int surah,
    int sec, {
    bool force = false,
  }) => h.record(
    reciterId: reciter,
    mainReciterId: reciter * 10,
    surahId: surah,
    position: Duration(seconds: sec),
    duration: const Duration(minutes: 10),
    force: force,
  );

  test('latest is the most recently played surah', () async {
    final h = ListeningHistory(box, clock: clock);
    await play(h, 1, 18, 30);
    now = now.add(const Duration(minutes: 1));
    await play(h, 2, 36, 5);
    expect(h.latest!.surahId, 36);
    expect(h.entries.map((e) => e.surahId), [36, 18]);
  });

  test('replaying a surah moves it to the top without duplicating', () async {
    final h = ListeningHistory(box, clock: clock);
    await play(h, 1, 18, 30);
    now = now.add(const Duration(minutes: 1));
    await play(h, 2, 36, 5);
    now = now.add(const Duration(minutes: 1));
    await play(h, 1, 18, 60);
    expect(h.entries.map((e) => e.key), ['1:18', '2:36']);
    expect(
      h.resumePosition(reciterId: 1, surahId: 18),
      const Duration(seconds: 60),
    );
  });

  test('position updates are throttled unless forced', () async {
    final h = ListeningHistory(box, clock: clock);
    await play(h, 1, 18, 10);
    now = now.add(const Duration(seconds: 2));
    await play(h, 1, 18, 12);
    expect(h.latest!.position, const Duration(seconds: 10));
    await play(h, 1, 18, 13, force: true);
    expect(h.latest!.position, const Duration(seconds: 13));
    now = now.add(const Duration(seconds: 6));
    await play(h, 1, 18, 19);
    expect(h.latest!.position, const Duration(seconds: 19));
  });

  test('a finished surah resumes from the start', () async {
    final h = ListeningHistory(box, clock: clock);
    await play(h, 1, 18, 598, force: true);
    expect(h.latest!.isFinished, isTrue);
    expect(h.resumePosition(reciterId: 1, surahId: 18), Duration.zero);
  });

  test('survives a restart and keeps only the newest entries', () async {
    final h = ListeningHistory(box, clock: clock, maxEntries: 3);
    for (var s = 1; s <= 5; s++) {
      now = now.add(const Duration(minutes: 1));
      await play(h, 1, s, s);
    }
    expect(h.entries.map((e) => e.surahId), [5, 4, 3]);
    final reopened = ListeningHistory(box, clock: clock, maxEntries: 3);
    expect(reopened.entries.map((e) => e.surahId), [5, 4, 3]);
    expect(reopened.latest!.mainReciterId, 10);
    expect(box.length, 3);
  });

  test('ignores corrupt rows', () async {
    await box.put('bad', {'reciterId': 'x'});
    await box.put('also bad', 42);
    final h = ListeningHistory(box, clock: clock);
    expect(h.entries, isEmpty);
  });
}
