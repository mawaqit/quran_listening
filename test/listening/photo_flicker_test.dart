import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';
import 'package:mawaqit_quran_listening/src/listening/reciter_artwork.dart';

/// A reciter's photo saved on the device appears without the default avatar
/// flashing first, and at once where it was already shown.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('photos');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => dir.path,
        );
    ReciterArtwork.reset();
    imageCache
      ..clear()
      ..clearLiveImages();
    final photos = CacheManager(
      Config(
        'photos${DateTime.now().microsecondsSinceEpoch}',
        repo: JsonCacheInfoRepository(path: '${dir.path}/photos.json'),
      ),
    );
    ReciterArtwork.photos = photos;
    await photos.putFile(
      reciterPictureUrl(41),
      File('assets/icons/media_logo.png').readAsBytesSync(),
      fileExtension: 'png',
    );
  });

  tearDown(ReciterArtwork.reset);

  bool avatarShown() =>
      find
          .byWidgetPredicate((w) => w is Image && w.image is AssetImage)
          .evaluate()
          .isNotEmpty;

  /// Whether a photo is drawn, fully faded in.
  bool photoShown(WidgetTester tester) => find
      .byWidgetPredicate((w) => w is RawImage && w.image != null)
      .evaluate()
      .any(
        (e) => find
            .ancestor(
              of: find.byWidget(e.widget),
              matching: find.byType(FadeTransition),
            )
            .evaluate()
            .every((f) => (f.widget as FadeTransition).opacity.value == 1),
      );

  Future<void> show(
    WidgetTester tester,
    int id, {
    double size = 56,
    String page = 'home',
  }) => tester.pumpWidget(
    MaterialApp(
      home: Center(
        key: ValueKey(page),
        child: ReciterPhoto(mainReciterId: id, size: size),
      ),
    ),
  );

  /// Shows [id] until its photo is there; whether the avatar was seen.
  Future<bool> watch(
    WidgetTester tester,
    int id, {
    double size = 56,
    String page = 'home',
  }) async {
    await show(tester, id, size: size, page: page);
    var avatar = false;
    var steps = 0;
    // The avatar is a picture too: the photo is there once that one is gone.
    while (!photoShown(tester) || avatarShown()) {
      avatar |= avatarShown();
      expect(++steps, lessThan(100), reason: 'the photo never showed');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    return avatar;
  }

  /// Lets the cache's own clean-up timers finish.
  Future<void> finish(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 20));

  testWidgets('a saved photo never shows the default avatar', (tester) async {
    expect(await watch(tester, 41), isFalse);
    await finish(tester);
  });

  testWidgets('a photo already shown is there at once at another size', (
    tester,
  ) async {
    await watch(tester, 41);
    for (final size in [40.0, 44.0, 78.0, 104.0]) {
      await show(tester, 41, size: size, page: 'page $size');
      expect(photoShown(tester), isTrue, reason: 'size $size');
      expect(avatarShown(), isFalse, reason: 'size $size');
    }
    // The large one sharpens without a gap.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
      expect(photoShown(tester), isTrue, reason: 'step $i');
    }
    await finish(tester);
  });

  testWidgets('a reciter known to have no photo shows the avatar at once', (
    tester,
  ) async {
    late Box box;
    await tester.runAsync(() async {
      Hive.init(dir.path);
      box = await Hive.openBox('prefs');
      ReciterArtwork.rememberIn(box);
      ReciterArtwork.photoFailed(82, HttpExceptionWithStatus(404, 'none'));
      ReciterArtwork.photoFailed(41, const SocketException('offline'));
      // The app is opened again.
      final photos = ReciterArtwork.photos;
      ReciterArtwork.reset();
      ReciterArtwork.photos = photos;
      ReciterArtwork.rememberIn(box);
    });
    await show(tester, 82);
    expect(avatarShown(), isTrue);
    await show(tester, 41, page: 'other');
    expect(avatarShown(), isFalse, reason: 'offline says nothing');
    await finish(tester);
    await tester.runAsync(Hive.close);
  });

  testWidgets('a photo added later replaces the avatar, and is remembered', (
    tester,
  ) async {
    ReciterArtwork.photoFailed(41, HttpExceptionWithStatus(404, 'none'));
    expect(await watch(tester, 41), isTrue);
    expect(ReciterArtwork.hasNoPhoto(41), isFalse);
    expect(avatarShown(), isFalse);
    await finish(tester);
  });
}
