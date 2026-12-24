import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import 'package:mawaqit_quran_listening/src/ui/listening/tiles.dart'
    show ListeningSurahTile;

import '_harness.dart';

/// Records the queue instead of playing it.
class FakeAudio extends AudioPlayerProvider {
  List<(int, int)>? queued;
  int? startIndex;

  @override
  Future<void> disposePlayer({bool notify = true}) async {}

  @override
  void subscribeToStreams() {}

  @override
  Future<void> setPlaylist(
    List<AudioSource> playlist,
    List<SurahModel> chaptersList,
    List<Reciter> reciter1,
    PlayerType playerType1, {
    int? index,
  }) async {
    queued = [
      for (var i = 0; i < chaptersList.length; i++)
        (reciter1[i].id, chaptersList[i].id),
    ];
    startIndex = index;
  }
}

void main() {
  late ListeningTestEnv env;
  late FakeAudio audio;

  setUp(() async {
    env = ListeningTestEnv();
    await env.setUp();
    env.audio = audio = FakeAudio();
  });

  tearDown(() => env.tearDown());

  Future<void> saveDownload(int reciterId, int surahId) async {
    final f = File('${env.dir.path}/$reciterId-$surahId.mp3')
      ..writeAsStringSync('x');
    final raw =
        json.decode(ReciterHiveManager().getDownloadedRecitation())
            as Map<String, dynamic>;
    (raw['$reciterId'] ??= <String, dynamic>{})['$surahId'] = f.path;
    await ReciterHiveManager().recitationsBox.put(
      DownloadedRecitationPath,
      json.encode(raw),
    );
    await env.downloads.loadDownloadedRecitations();
  }

  Future<void> saveAll(WidgetTester tester) async {
    // Two reciters, saved in this order; Downloads lists newest first.
    await tester.runAsync(() async {
      await saveDownload(1, 1);
      await saveDownload(3, 18);
      await saveDownload(1, 36);
    });
  }

  /// The rows in the order the Downloads screen shows them.
  List<(int, int)> shownOrder(WidgetTester tester) {
    final row = RegExp(r'^download_row_(\d+):(\d+)$');
    return [
      for (final w in tester.widgetList(find.byType(ListeningSurahTile)))
        if (w.key case ValueKey<String>(:final value) when row.hasMatch(value))
          (
            int.parse(row.firstMatch(value)!.group(1)!),
            int.parse(row.firstMatch(value)!.group(2)!),
          ),
    ];
  }

  testWidgets('playing from Downloads plays on through Downloads only', (
    tester,
  ) async {
    await saveAll(tester);
    await tester.pumpWidget(env.app(const DownloadsScreen()));
    await settle(tester);

    final order = shownOrder(tester);
    expect(order, hasLength(3));
    await tester.tap(find.byKey(const Key('download_row_3:18')));
    await settle(tester);
    expect(audio.queued, order, reason: 'not all of reciter 3');
    expect(audio.startIndex, order.indexOf((3, 18)));
  });

  testWidgets('a downloaded card on the home queues the downloads too', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await saveAll(tester);
    await tester.pumpWidget(env.app(const ListeningHome()));
    await settle(tester);

    final card = find.byKey(const Key('downloaded_card_1_1'));
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable:
          find
              .descendant(
                of: find.byKey(const Key('listening_home_list')),
                matching: find.byType(Scrollable),
              )
              .first,
    );
    await tester.tap(card);
    await settle(tester);
    // The same list and order as the Downloads screen.
    await tester.pumpWidget(env.app(const DownloadsScreen()));
    await settle(tester);
    final order = shownOrder(tester);
    expect(audio.queued, order);
    expect(audio.startIndex, order.indexOf((1, 1)));
  });
}
