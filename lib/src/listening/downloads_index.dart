import 'dart:convert';

import 'package:flutter/foundation.dart';

/// A surah saved on the device.
@immutable
class DownloadedSurah {
  const DownloadedSurah({
    required this.reciterId,
    required this.surahId,
    required this.path,
  });

  /// The recitation (moshaf) id, as [Reciter.id].
  final int reciterId;
  final int surahId;
  final String path;

  @override
  bool operator ==(Object other) =>
      other is DownloadedSurah &&
      other.reciterId == reciterId &&
      other.surahId == surahId &&
      other.path == path;

  @override
  int get hashCode => Object.hash(reciterId, surahId, path);
}

/// Read-only view of what is downloaded, built from the JSON that
/// [ReciterHiveManager.getDownloadedRecitation] stores:
/// `{"<reciterId>": {"<surahId>": "<path>"}}`.
///
/// Used by the Downloads screen, the download chips, Download all, and the
/// offline state (which surahs can still play).
class DownloadsIndex {
  DownloadsIndex(Iterable<DownloadedSurah> surahs)
    : surahs = List.unmodifiable(surahs) {
    for (final s in this.surahs) {
      (_byReciter[s.reciterId] ??= {})[s.surahId] = s;
    }
  }

  /// Parses the stored JSON. Bad entries are skipped, never thrown.
  factory DownloadsIndex.fromStoredJson(String? raw) {
    if (raw == null || raw.isEmpty) return DownloadsIndex(const []);
    Object? decoded;
    try {
      decoded = json.decode(raw);
    } on FormatException {
      return DownloadsIndex(const []);
    }
    if (decoded is! Map) return DownloadsIndex(const []);
    final surahs = <DownloadedSurah>[];
    decoded.forEach((reciterKey, chapters) {
      final reciterId = int.tryParse('$reciterKey');
      if (reciterId == null || chapters is! Map) return;
      chapters.forEach((surahKey, path) {
        final surahId = int.tryParse('$surahKey');
        if (surahId == null || path is! String || path.isEmpty) return;
        surahs.add(
          DownloadedSurah(reciterId: reciterId, surahId: surahId, path: path),
        );
      });
    });
    return DownloadsIndex(surahs);
  }

  final List<DownloadedSurah> surahs;
  final Map<int, Map<int, DownloadedSurah>> _byReciter = {};

  bool get isEmpty => surahs.isEmpty;
  int get count => surahs.length;

  /// Recitation ids that have at least one surah saved.
  Iterable<int> get reciterIds => _byReciter.keys;

  bool isDownloaded({required int reciterId, required int surahId}) =>
      _byReciter[reciterId]?.containsKey(surahId) ?? false;

  String? pathFor({required int reciterId, required int surahId}) =>
      _byReciter[reciterId]?[surahId]?.path;

  /// Saved surahs of one recitation, by surah number.
  List<DownloadedSurah> forReciter(int reciterId) {
    final list = _byReciter[reciterId]?.values.toList() ?? [];
    return list..sort((a, b) => a.surahId.compareTo(b.surahId));
  }

  int countFor(int reciterId) => _byReciter[reciterId]?.length ?? 0;

  /// True when every surah in [surahIds] is saved for [reciterId]; used to
  /// hide Download all.
  bool hasAll({required int reciterId, required Iterable<int> surahIds}) {
    final saved = _byReciter[reciterId];
    if (saved == null) return false;
    return surahIds.every(saved.containsKey);
  }
}
