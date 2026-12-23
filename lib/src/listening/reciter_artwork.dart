import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:hive/hive.dart';
import 'package:mawaqit_core_logger/mawaqit_core_logger.dart';
import 'package:path_provider/path_provider.dart';

import '../../generated/assets.dart';
import '../core/api/quran_api.dart';

/// The reciters' photos: where they are saved, which reciters have none, and
/// the lock screen's artwork: the photo, or the Mawaqit logo for the many
/// reciters without one. The lock screen shows nothing when its picture fails
/// to load, so this finds out first.
class ReciterArtwork {
  ReciterArtwork._();

  /// The photos saved on the device. Apart from the app's other images, which
  /// would push them out: those share room for 200.
  static BaseCacheManager get photos => _photos ??= _openPhotos();
  static BaseCacheManager? _photos;
  static BaseCacheManager _openPhotos() => CacheManager(
    Config(
      'reciterPhotos',
      stalePeriod: const Duration(days: 90),
      maxNrOfCacheObjects: 400,
    ),
  );
  @visibleForTesting
  static set photos(BaseCacheManager photos) => _photos = photos;

  /// Loads a photo into [photos].
  @visibleForTesting
  static Future<File> Function(String url) loadPhoto = _loadPhoto;
  static Future<File> _loadPhoto(String url) => photos.getSingleFile(url);

  /// Folder the logo is copied to: the lock screen can't read app assets.
  @visibleForTesting
  static Future<Directory> Function() logoFolder = getTemporaryDirectory;

  /// How long starting a surah may wait to know whether there is a photo.
  static const _maxWait = Duration(seconds: 1);

  static final Map<int, Uri> _withPhoto = {};
  static final Set<int> _withoutPhoto = {};
  static Future<Uri?>? _logo;

  @visibleForTesting
  static void reset() {
    _withPhoto.clear();
    _withoutPhoto.clear();
    _logo = null;
    _box = null;
    _photos = null;
    loadPhoto = _loadPhoto;
    logoFolder = getTemporaryDirectory;
  }

  static const _boxKey = 'recitersWithoutPhoto';
  static Box? _box;

  /// Keeps in [box] which reciters have no photo, so that their avatar shows
  /// at once the next time the app is opened.
  static void rememberIn(Box box) {
    _box = box;
    final saved = box.get(_boxKey);
    if (saved is List) _withoutPhoto.addAll(saved.whereType<int>());
  }

  /// Whether the last answer for this reciter was that there is no photo.
  static bool hasNoPhoto(int mainReciterId) =>
      _withoutPhoto.contains(mainReciterId);

  /// Notes that a photo loaded: one may be added for a reciter without.
  static void photoLoaded(int mainReciterId) {
    if (_withoutPhoto.remove(mainReciterId)) _save();
  }

  static void _save() =>
      unawaited(_box?.put(_boxKey, _withoutPhoto.toList()) ?? Future.value());

  /// Notes that a photo failed to load: with a 4xx the reciter has none.
  /// Anything else, such as being offline, says nothing about it.
  static void photoFailed(int mainReciterId, Object error) {
    if (error is HttpExceptionWithStatus &&
        error.statusCode >= 400 &&
        error.statusCode < 500) {
      if (_withoutPhoto.add(mainReciterId)) _save();
    }
  }

  /// The artwork of each of [mainReciterIds]; null where even the logo
  /// can't be read.
  static Future<Map<int?, Uri?>> forReciters(
    Iterable<int?> mainReciterIds,
  ) async {
    final ids = mainReciterIds.toSet();
    final uris = await Future.wait(ids.map(_for));
    return Map.fromIterables(ids, uris);
  }

  static Future<Uri?> _for(int? id) async {
    if (id == null || _withoutPhoto.contains(id)) return _logoUri();
    final url = reciterPictureUrl(id);
    if (_withPhoto[id] case final photo?) return photo;
    try {
      // The saved file: the lock screen doesn't download it again.
      final file = await loadPhoto(url).timeout(_maxWait);
      return _withPhoto[id] = file.absolute.uri;
    } on TimeoutException {
      // Slow: most reciters have a photo, let the lock screen load it.
      return Uri.parse(url);
    } catch (e) {
      photoFailed(id, e);
      return _logoUri();
    }
  }

  static Future<Uri?> _logoUri() => _logo ??= _copyLogo();

  static Future<Uri?> _copyLogo() async {
    try {
      final data = await rootBundle.load(
        'packages/mawaqit_quran_listening/${Assets.iconsMediaLogo}',
      );
      final folder = await logoFolder();
      final file = File('${folder.path}/listening_logo.png');
      await file.writeAsBytes(data.buffer.asUint8List());
      return file.uri;
    } catch (e, stackTrace) {
      Log.e('No lock screen logo: $e', error: e, stackTrace: stackTrace);
      _logo = null;
      return null;
    }
  }
}
