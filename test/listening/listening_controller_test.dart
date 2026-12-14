import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_fixtures.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('listening_ctrl');
    Hive.init(dir.path);
    ReciterHiveManager().recitationsBox = await Hive.openBox(
      'r${DateTime.now().microsecondsSinceEpoch}',
    );
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<String> saved(int reciter, int surah) async {
    final f = File('${dir.path}/$reciter-$surah.mp3')..writeAsStringSync('x');
    final raw =
        json.decode(ReciterHiveManager().getDownloadedRecitation())
            as Map<String, dynamic>;
    (raw['$reciter'] ??= <String, dynamic>{})['$surah'] = f.path;
    await ReciterHiveManager().recitationsBox.put(
      DownloadedRecitationPath,
      json.encode(raw),
    );
    return f.path;
  }

  test('downloads index follows the stored JSON', () async {
    final c = ListeningController();
    expect(c.downloads.isEmpty, isTrue);
    await saved(12, 18);
    expect(c.downloads.isDownloaded(reciterId: 12, surahId: 18), isTrue);
  });

  test('deleteDownloads removes files and entries in one pass', () async {
    final keep = await saved(12, 1);
    final gone1 = await saved(12, 18);
    final gone2 = await saved(30, 36);
    final c = ListeningController();
    final downloads = DownloadController(reciterId: '');
    await downloads.loadDownloadedRecitations();

    final deleted = await c.deleteDownloads(downloads, [
      DownloadedSurah(reciterId: 12, surahId: 18, path: gone1),
      DownloadedSurah(reciterId: 30, surahId: 36, path: gone2),
      const DownloadedSurah(reciterId: 99, surahId: 1, path: '/nope'),
    ]);

    expect(deleted, 2);
    expect(File(gone1).existsSync(), isFalse);
    expect(File(gone2).existsSync(), isFalse);
    expect(File(keep).existsSync(), isTrue);
    expect(c.downloads.count, 1);
    expect(c.downloads.reciterIds, [12]);
    expect(
      downloads.singleSavedRecitation(reciterId: 12, recitationId: 18),
      isNull,
    );
    expect(
      downloads.singleSavedRecitation(reciterId: 12, recitationId: 1),
      keep,
    );
  });

  test('index and groups are cached per reciters list', () {
    final c = ListeningController();
    final list = [recitation(1), recitation(2, main: 1)];
    expect(identical(c.surahIndex(list), c.surahIndex(list)), isTrue);
    expect(identical(c.groups(list), c.groups(list)), isTrue);
    expect(c.groups(list), hasLength(1));
    expect(identical(c.groups(list), c.groups([...list])), isFalse);
  });

  test('suggested puts popular reciters first and skips favourites', () {
    final c = ListeningController()..popularMainReciterIds = [3];
    final list = [
      recitation(1, surahs: [1]),
      recitation(2),
      recitation(3),
    ];
    expect(c.suggested(list).map((g) => g.mainReciterId), [3, 2, 1]);
    expect(
      c.suggested(list, exceptMainReciterIds: {3}).map((g) => g.mainReciterId),
      [2, 1],
    );
  });

  test('suggested leads with the well-known reciters by default', () {
    final c = ListeningController();
    final list = [recitation(7), recitation(54), recitation(123)];
    expect(c.suggested(list).map((g) => g.mainReciterId), [123, 54, 7]);
  });
}
