import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

/// One surah the user listened to: what, with whom, and where they stopped.
@immutable
class ListeningHistoryEntry {
  const ListeningHistoryEntry({
    required this.reciterId,
    required this.mainReciterId,
    required this.surahId,
    required this.position,
    required this.duration,
    required this.updatedAt,
  });

  /// The recitation (moshaf) id, as [Reciter.id].
  final int reciterId;
  final int? mainReciterId;
  final int surahId;
  final Duration position;

  /// Zero when not known yet.
  final Duration duration;
  final DateTime updatedAt;

  String get key => '$reciterId:$surahId';

  /// 0..1, or 0 when the duration is unknown.
  double get progress =>
      duration.inMilliseconds <= 0
          ? 0
          : (position.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);

  /// Listened to the end (within the last 5 seconds).
  bool get isFinished =>
      duration > Duration.zero &&
      duration - position <= const Duration(seconds: 5);

  ListeningHistoryEntry copyWith({
    Duration? position,
    Duration? duration,
    DateTime? updatedAt,
  }) => ListeningHistoryEntry(
    reciterId: reciterId,
    mainReciterId: mainReciterId,
    surahId: surahId,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'reciterId': reciterId,
    'mainReciterId': mainReciterId,
    'surahId': surahId,
    'positionMs': position.inMilliseconds,
    'durationMs': duration.inMilliseconds,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  static ListeningHistoryEntry? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final reciterId = raw['reciterId'];
    final surahId = raw['surahId'];
    final updatedAt = raw['updatedAt'];
    if (reciterId is! int || surahId is! int || updatedAt is! int) return null;
    return ListeningHistoryEntry(
      reciterId: reciterId,
      mainReciterId: raw['mainReciterId'] as int?,
      surahId: surahId,
      position: Duration(milliseconds: (raw['positionMs'] as int?) ?? 0),
      duration: Duration(milliseconds: (raw['durationMs'] as int?) ?? 0),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAt),
    );
  }
}

/// Recently played surahs, most recent first, kept on the device in Hive.
///
/// Feeds the Continue listening card and resuming where the user stopped.
/// Writes during playback are throttled to one every [saveInterval].
class ListeningHistory extends ChangeNotifier {
  ListeningHistory(
    this._box, {
    this.maxEntries = 30,
    this.saveInterval = const Duration(seconds: 5),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _entries =
        _box.values
            .map(ListeningHistoryEntry.fromMap)
            .whereType<ListeningHistoryEntry>()
            .toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  static const boxName = 'listening_history';

  /// Opens the Hive box (Hive must already be initialised).
  static Future<ListeningHistory> open() async =>
      ListeningHistory(await Hive.openBox(boxName));

  final Box _box;
  final int maxEntries;
  final Duration saveInterval;
  final DateTime Function() _clock;
  late List<ListeningHistoryEntry> _entries;
  DateTime? _lastSave;

  List<ListeningHistoryEntry> get entries => List.unmodifiable(_entries);

  /// The surah to offer on the Continue listening card.
  ListeningHistoryEntry? get latest => _entries.isEmpty ? null : _entries.first;

  /// Where to resume [surahId] with [reciterId]; zero if finished or unknown.
  Duration resumePosition({required int reciterId, required int surahId}) {
    final entry =
        _entries
            .where((e) => e.reciterId == reciterId && e.surahId == surahId)
            .firstOrNull;
    if (entry == null || entry.isFinished) return Duration.zero;
    return entry.position;
  }

  /// Records playback. Call it on every position update: it saves when a
  /// surah or reciter changes, when [force] is set (pause, stop, track end),
  /// or once every [saveInterval].
  Future<void> record({
    required int reciterId,
    required int? mainReciterId,
    required int surahId,
    required Duration position,
    Duration duration = Duration.zero,
    bool force = false,
  }) async {
    final now = _clock();
    final current = latest;
    final sameItem =
        current != null &&
        current.reciterId == reciterId &&
        current.surahId == surahId;
    final due = _lastSave == null || now.difference(_lastSave!) >= saveInterval;
    if (sameItem && !force && !due) return;

    final entry = ListeningHistoryEntry(
      reciterId: reciterId,
      mainReciterId: mainReciterId,
      surahId: surahId,
      position: position,
      duration:
          duration > Duration.zero
              ? duration
              : (sameItem ? current.duration : Duration.zero),
      updatedAt: now,
    );
    _entries
      ..removeWhere((e) => e.key == entry.key)
      ..insert(0, entry);
    final dropped =
        _entries.length > maxEntries
            ? _entries.sublist(maxEntries)
            : const <ListeningHistoryEntry>[];
    if (dropped.isNotEmpty) _entries = _entries.sublist(0, maxEntries);

    _lastSave = now;
    await _box.put(entry.key, entry.toMap());
    if (dropped.isNotEmpty) await _box.deleteAll(dropped.map((e) => e.key));
    notifyListeners();
  }

  Future<void> remove({required int reciterId, required int surahId}) async {
    final key = '$reciterId:$surahId';
    _entries.removeWhere((e) => e.key == key);
    await _box.delete(key);
    notifyListeners();
  }

  Future<void> clear() async {
    _entries.clear();
    await _box.clear();
    notifyListeners();
  }
}
