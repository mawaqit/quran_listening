import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_artwork.dart';

import '_fake_audio_platform.dart';
import '_harness.dart';

/// Reciters without a photo get the Mawaqit logo on the lock screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  var loads = 0;
  Object? failure;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('artwork');
    loads = 0;
    failure = null;
    ReciterArtwork.reset();
    ReciterArtwork.logoFolder = () async => folder;
    ReciterArtwork.loadPhoto = (_) async {
      loads++;
      if (failure != null) throw failure!;
      return File('${folder.path}/photo.jpg');
    };
  });

  tearDown(() {
    ReciterArtwork.reset();
    folder.deleteSync(recursive: true);
  });

  Future<Uri?> artwork(int? id) async =>
      (await ReciterArtwork.forReciters([id]))[id];

  final missing = HttpExceptionWithStatus(404, 'Not found');

  test('a reciter with a photo gets it', () async {
    // The saved file: nothing left to download.
    expect(await artwork(41), File('${folder.path}/photo.jpg').uri);
    await artwork(41);
    expect(loads, 1);
  });

  test('a reciter without a photo gets the logo', () async {
    failure = missing;
    final uri = await artwork(82);
    expect(uri!.scheme, 'file');
    expect(
      File.fromUri(uri).readAsBytesSync(),
      File('assets/icons/media_logo.png').readAsBytesSync(),
    );
    await artwork(82);
    expect(loads, 1);
  });

  test('without an id it is the logo', () async {
    expect((await artwork(null))!.scheme, 'file');
  });

  test('offline it is the logo for now, and the photo later', () async {
    failure = const SocketException('offline');
    expect((await artwork(41))!.scheme, 'file');
    failure = null;
    expect(await artwork(41), File('${folder.path}/photo.jpg').uri);
  });

  test('a photo the app failed to show is not asked for again', () async {
    ReciterArtwork.photoFailed(82, missing);
    expect((await artwork(82))!.scheme, 'file');
    expect(loads, 0);
  });

  test('a slow server does not hold up the surah', () async {
    ReciterArtwork.loadPhoto = (_) => Completer<File>().future;
    final watch = Stopwatch()..start();
    expect(await artwork(41), Uri.parse(reciterPictureUrl(41)));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  testWidgets('playing puts it on the lock screen; the last tap wins', (
    tester,
  ) async {
    JustAudioPlatform.instance = FakeAudioPlatform();
    final env = ListeningTestEnv();
    late BuildContext context;
    await tester.runAsync(env.setUp);
    await tester.pumpWidget(
      env.app(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final slow = Completer<void>();
    ReciterArtwork.loadPhoto = (url) async {
      if (url == reciterPictureUrl(1)) await slow.future;
      if (url == reciterPictureUrl(2)) throw missing;
      return File('${folder.path}/photo.jpg');
    };
    await tester.runAsync(() async {
      Future<bool> start(int reciter) => startListening(
        context,
        tracks: [
          ListeningTrack(
            Reciter(
              id: reciter,
              mainReciterId: reciter,
              reciterName: 'R$reciter',
              serverUrl: 'https://cdn.example/',
              mushaf: const [],
              surahsList: const ['1'],
            ),
            fakeSurahs().first,
          ),
        ],
      );
      final first = start(1);
      await start(2);
      slow.complete();
      await first;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    final source = env.audio.audioPlayer.audioSources.single as UriAudioSource;
    final item = source.tag as MediaItem;
    expect(item.artist, 'R2');
    expect(item.artUri!.scheme, 'file');
    await tester.runAsync(() => env.audio.disposePlayer(notify: false));
    await tester.runAsync(env.tearDown);
  });
}
