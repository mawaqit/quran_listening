import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mawaqit_mobile_i18n/gen_l10n/app_localizations.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_artwork.dart';
import 'package:provider/provider.dart';

import '_fixtures.dart';

class FakeFavourites extends FavoriteReciter {
  FakeFavourites([List<String> ids = const []]) : _ids = [...ids];
  final List<String> _ids;

  @override
  List<String> get favoriteReciterUuids => _ids;

  @override
  Future<void> fetchFavoriteReciter() async {}

  @override
  Future<bool> addReciterToFavorite(String uuid) async {
    _ids.add(uuid);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> removeReciterFromFavorite(String uuid) async {
    _ids.remove(uuid);
    notifyListeners();
    return true;
  }
}

List<SurahModel> fakeSurahs() => [
  for (var i = 1; i <= 114; i++)
    SurahModel(
      id: i,
      name: switch (i) {
        1 => 'Al-Fatihah',
        18 => 'Al-Kahf',
        36 => 'Ya-Sin',
        67 => 'Al-Mulk',
        112 => 'Al-Ikhlas',
        _ => 'Surah $i',
      },
      makkia: 1,
    ),
];

/// Reciters: a complete one (Alafasy), a partial one (Partial: 1, 2, 36)
/// and another complete one (Sudais).
List<Reciter> fakeReciters() => [
  recitation(1, name: 'Mishary Alafasy'),
  recitation(2, name: 'Partial Reciter', surahs: [1, 2, 36]),
  recitation(3, name: 'Abdul Rahman Al-Sudais'),
];

/// Reciter photos as when offline with none saved: the real ones need the
/// device's folders, a database and the network.
class _NoPhotos extends Fake implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool? withProgress,
  }) => Stream.error(const SocketException('offline'));

  /// For the lock screen: never there, so playing goes on without it.
  @override
  Future<Never> getSingleFile(
    String url, {
    String key = '',
    Map<String, String> headers = const {},
  }) => Completer<Never>().future;
}

/// Everything the Listening screens read, backed by temp Hive boxes.
class ListeningTestEnv {
  late Directory dir;
  late ListeningController controller;
  late ListeningHistory history;
  late Box historyBox;
  late RecitorsProvider reciters;
  late RecitationsManager recitations;
  late DownloadController downloads;
  late AudioPlayerProvider audio;
  late FakeFavourites favourites;
  bool online = true;

  /// The device's network changes, as connectivity_plus would send them.
  final network = StreamController<Object?>.broadcast();

  Future<void> setUp({
    List<Reciter>? reciterList,
    List<String> favouriteIds = const [],
  }) async {
    dir = await Directory.systemTemp.createTemp('listening_ui');
    Hive.init(dir.path);
    final tag = DateTime.now().microsecondsSinceEpoch;
    ReciterArtwork.photos = _NoPhotos();
    ReciterHiveManager().recitationsBox = await Hive.openBox('rec$tag');
    ReciterHiveManager().recitersBox = await Hive.openBox('reciters$tag');
    historyBox = await Hive.openBox('hist$tag');
    history = ListeningHistory(historyBox);
    controller =
        ListeningController(
            connectivity: ListeningConnectivity(
              check: () async => online,
              networkChanges: network.stream,
            ),
          )
          ..historyForTesting = history
          ..prefsBox = await Hive.openBox('prefs$tag');
    reciters =
        RecitorsProvider(QuranListeningRepository(ReciterHiveManager()))
          ..reciters = reciterList ?? fakeReciters()
          ..state = RecitersScreenState.success;
    recitations = RecitationsManager()..surahs = fakeSurahs();
    downloads = DownloadController(reciterId: '');
    await downloads.loadDownloadedRecitations();
    audio = AudioPlayerProvider();
    favourites = FakeFavourites(favouriteIds);
  }

  Future<void> tearDown() async {
    await Hive.close();
    await dir.delete(recursive: true);
  }

  Widget app(
    Widget child, {
    Locale locale = const Locale('en'),
    bool dark = false,
  }) => MultiProvider(
    providers: [
      ChangeNotifierProvider<ListeningController>.value(value: controller),
      ChangeNotifierProvider<RecitorsProvider>.value(value: reciters),
      ChangeNotifierProvider<RecitationsManager>.value(value: recitations),
      ChangeNotifierProvider<DownloadController>.value(value: downloads),
      ChangeNotifierProvider<AudioPlayerProvider>.value(value: audio),
      ChangeNotifierProvider<FavoriteReciter>.value(value: favourites),
    ],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff490094),
          brightness: dark ? Brightness.dark : Brightness.light,
        ),
      ),
      home: Scaffold(body: child),
    ),
  );
}

/// Lets toasts and short animations finish without waiting on endless ones
/// (equaliser, skeleton shimmer).
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
