import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mawaqit_core_logger/mawaqit_core_logger.dart';
import 'package:provider/provider.dart';

import '../core/database/hive_manager.dart';
import '../models/reciter.dart';
import '../models/surah_model.dart';
import '../providers/audio_provider.dart';
import '../providers/download_controller.dart';
import '../providers/recitation_controller.dart';
import '../providers/reciters_controller.dart';
import '../utils/listening_utils/surah_availability.dart';
import 'connectivity_state.dart';
import 'downloads_index.dart';
import 'listening_history.dart';
import 'reciter_artwork.dart';
import 'listening_playback.dart';
import 'reciter_group.dart';
import 'surah_reciter_index.dart';

/// Well-known reciters (mp3quran main reciter ids), most famous first, for
/// Suggested and Most popular. All have a photo on the MAWAQIT CDN (checked
/// December 2026), so suggestions never show the placeholder.
const List<int> kPopularMainReciterIds = [
  123, // Mishary Alafasy
  54, // Abdulrahman Al-Sudais
  31, // Saud Al-Shuraim
  102, // Maher Al Meaqli
  51, // Abdulbasit Abdulsamad
  112, // Mohammed Siddiq Al-Minshawi
  118, // Mahmoud Khalil Al-Hussary
  30, // Saad Al-Ghamdi
  4, // Abu Bakr Al-Shatri
  5, // Ahmad Al-Ajmy
  92, // Yasser Al-Dosari
  86, // Nasser Al-Qatami
  81, // Fares Abbad
  89, // Hani Ar-Rifai
  76, // Ali Jaber
  20, // Khalid Al-Jaleel
  12, // Idrees Abkar
  62, // Abdullah Al-Juhany
  43, // Salah Al-Budair
  111, // Mohammed Jibreel
  205, // Ahmad Al-Huthaifi
  253, // Islam Sobhi
  106, // Mohammad Al-Tablaway
  67, // Abdulmohsen Al-Qasim
  178, // Ibrahim Al-Dosari
  236, // Abdulrahman Al-Majed
  24, // Khalifa Al-Tunaiji
];

/// State shared by every Listening screen, sheet and the mini player.
///
/// One instance for the app ([instance]), so sheets and routes pushed above
/// the Listening tab see the same history, progress and caches. The app may
/// register it with `ChangeNotifierProvider.value(value: ListeningController.instance)`;
/// the package's own pages provide it themselves when it isn't registered.
class ListeningController extends ChangeNotifier {
  ListeningController({ListeningConnectivity? connectivity})
    : connectivity = connectivity ?? ListeningConnectivity() {
    // The screens read the offline state through the controller.
    this.connectivity.addListener(notifyListeners);
  }

  static final ListeningController instance = ListeningController();

  final ListeningConnectivity connectivity;

  /// The Listening screens open above the home (a reciter, Downloads...),
  /// bottom first. The Listening shell is thrown away when the user leaves
  /// the tab or switches to Reading; it reopens these when it comes back, so
  /// the user lands where they left.
  final List<WidgetBuilder> openScreens = [];

  /// 0..1 progress of the playing surah. Only the progress rings listen to
  /// it, so position ticks never rebuild whole screens.
  final ValueNotifier<double> progress = ValueNotifier(0);

  /// Position of the playing surah, for the full player's slider.
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  ListeningHistory? _history;
  ListeningHistory? get history => _history;
  Future<void>? _opening;

  /// Main reciter ids shown first in suggestions and reciter lists:
  /// [kPopularMainReciterIds] unless the app gives another list.
  List<int> _popularMainReciterIds = kPopularMainReciterIds;
  List<int> get popularMainReciterIds => _popularMainReciterIds;
  set popularMainReciterIds(List<int> ids) {
    _popularMainReciterIds = List.unmodifiable(ids);
    _indexSource = null;
    notifyListeners();
  }

  /// Opens the history box. Safe to call often.
  Future<void> ensureReady() {
    return _opening ??= () async {
      try {
        _history = await ListeningHistory.open();
        _history!.addListener(notifyListeners);
        _prefs = await Hive.openBox(prefsBoxName);
        ReciterArtwork.rememberIn(_prefs!);
        notifyListeners();
      } catch (e, st) {
        Log.e('Listening history unavailable: $e', error: e, stackTrace: st);
      }
    }();
  }

  // ------------------------------------------------------------------- prefs

  static const prefsBoxName = 'listening_prefs';
  Box? _prefs;

  /// Lets tests (or the app) use an already opened box.
  @visibleForTesting
  set prefsBox(Box box) => _prefs = box;
  @visibleForTesting
  set historyForTesting(ListeningHistory h) {
    _history = h..addListener(notifyListeners);
    _opening = Future.value();
  }

  /// The recitation the user picked for a reciter, if any.
  int? chosenRecitationId(int? mainReciterId) =>
      mainReciterId == null
          ? null
          : _prefs?.get('recitation:$mainReciterId') as int?;

  Future<void> chooseRecitation(int? mainReciterId, int recitationId) async {
    if (mainReciterId == null) return;
    await _prefs?.put('recitation:$mainReciterId', recitationId);
    notifyListeners();
  }

  /// Main reciter ids of the history, newest first, leaving out those the
  /// user removed from Recent since they last played them.
  List<int> recentMainReciterIds({int limit = 10}) {
    final ids = <int>[];
    for (final e in _history?.entries ?? const <ListeningHistoryEntry>[]) {
      final id = e.mainReciterId ?? e.reciterId;
      if (ids.contains(id)) continue;
      final hiddenAt = _prefs?.get('hiddenRecent:$id') as int?;
      if (hiddenAt != null && e.updatedAt.millisecondsSinceEpoch <= hiddenAt) {
        continue;
      }
      ids.add(id);
      if (ids.length == limit) break;
    }
    return ids;
  }

  /// Hides reciters from Recent until they are played again.
  Future<void> removeFromRecent(Iterable<int> mainReciterIds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final id in mainReciterIds) {
      await _prefs?.put('hiddenRecent:$id', now);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- playback

  AudioPlayerProvider? _audio;
  final List<StreamSubscription<dynamic>> _subs = [];

  /// Follows [audio]'s position (for the rings and the history). Idempotent.
  void attach(AudioPlayerProvider audio) {
    if (identical(_audio, audio)) return;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _audio = audio;
    final player = audio.audioPlayer;
    _subs
      ..add(player.positionStream.listen(_onPosition))
      ..add(
        player.playerStateStream.listen((state) {
          if (!state.playing ||
              state.processingState == ProcessingState.completed) {
            _record(force: true);
          }
        }),
      )
      ..add(player.currentIndexStream.listen((_) => _record(force: true)));
  }

  void _onPosition(Duration playerPosition) {
    final audio = _audio;
    if (audio == null) return;
    final p = audio.heldPosition ?? playerPosition;
    final total = audio.audioPlayer.duration ?? Duration.zero;
    position.value = p;
    progress.value =
        total.inMilliseconds <= 0
            ? 0
            : (p.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    _record();
  }

  void _record({bool force = false}) {
    final audio = _audio;
    final history = _history;
    if (audio == null || history == null) return;
    final reciter = audio.playingRecitor;
    final surah = audio.playingChapter;
    if (reciter == null || surah == null) return;
    final pos = audio.heldPosition ?? audio.audioPlayer.position;
    if (pos <= Duration.zero && !force) return;
    unawaited(
      history.record(
        reciterId: reciter.id,
        mainReciterId: reciter.mainReciterId,
        surahId: surah.id,
        position: pos,
        duration: audio.audioPlayer.duration ?? Duration.zero,
        force: force,
      ),
    );
  }

  // ------------------------------------------------------------------ caches

  List<Reciter>? _indexSource;
  SurahReciterIndex _index = SurahReciterIndex(const []);
  List<Reciter>? _groupsSource;
  List<ReciterGroup> _groups = const [];
  String? _downloadsSource;
  DownloadsIndex _downloads = DownloadsIndex(const []);

  /// Which recitations provide each surah, rebuilt only when [reciters]
  /// is a new list.
  SurahReciterIndex surahIndex(List<Reciter> reciters) {
    if (!identical(reciters, _indexSource)) {
      _indexSource = reciters;
      _index = SurahReciterIndex(
        reciters,
        popularMainReciterIds: _popularMainReciterIds,
      );
    }
    return _index;
  }

  /// One entry per reciter, rebuilt only when [reciters] is a new list.
  List<ReciterGroup> groups(List<Reciter> reciters) {
    if (!identical(reciters, _groupsSource)) {
      _groupsSource = reciters;
      _groups = groupRecitations(reciters);
    }
    return _groups;
  }

  /// What is saved on the device, from the stored downloads JSON.
  DownloadsIndex get downloads {
    String raw;
    try {
      raw = ReciterHiveManager().getDownloadedRecitation();
    } catch (_) {
      raw = '{}'; // Hive not opened (tests, or before app start-up).
    }
    if (raw != _downloadsSource) {
      _downloadsSource = raw;
      _downloads = DownloadsIndex.fromStoredJson(raw);
    }
    return _downloads;
  }

  /// Groups shown under Suggested: popular ones first, then the most
  /// complete, leaving out favourites.
  List<ReciterGroup> suggested(
    List<Reciter> reciters, {
    Set<int> exceptMainReciterIds = const {},
    int limit = 8,
  }) {
    final rank = {
      for (var i = 0; i < _popularMainReciterIds.length; i++)
        _popularMainReciterIds[i]: i,
    };
    final list =
        groups(reciters)
            .where((g) => !exceptMainReciterIds.contains(g.mainReciterId))
            .toList()
          ..sort((a, b) {
            final ra = rank[a.mainReciterId] ?? rank.length;
            final rb = rank[b.mainReciterId] ?? rank.length;
            if (ra != rb) return ra.compareTo(rb);
            return (a.primary.hasMissingSurahs ? 1 : 0).compareTo(
              b.primary.hasMissingSurahs ? 1 : 0,
            );
          });
    return list.take(limit).toList();
  }

  // --------------------------------------------------------------- downloads

  /// Starts saving [surah] for offline listening.
  Future<void> download(
    BuildContext context,
    Reciter reciter,
    SurahModel surah,
  ) {
    return context.read<DownloadController>().downloadRecite(
      context: context,
      url: surahAudioUrl(reciter, surah.id),
      reciterId: '${reciter.id}',
      chapterId: '${surah.id}',
    );
  }

  Future<void> cancelDownload(
    BuildContext context,
    Reciter reciter,
    int surahId,
  ) {
    return context.read<DownloadController>().cancelDownload(
      reciterId: '${reciter.id}',
      chapterId: '$surahId',
    );
  }

  /// Queues every surah of [reciter]'s recitation that isn't saved yet.
  Future<void> downloadAll(
    BuildContext context,
    Reciter reciter,
    List<SurahModel> allSurahs,
  ) {
    return context.read<DownloadController>().queueBulkDownloads(
      context: context,
      reciter: reciter,
      surahs: [
        for (final s in allSurahs)
          if (reciter.offersSurah(s.id)) s,
      ],
    );
  }

  /// Deletes [surahs] from the device in one pass (one storage write, no
  /// toast per file), then refreshes the download state.
  Future<int> deleteDownloads(
    DownloadController controller,
    Iterable<DownloadedSurah> surahs,
  ) async {
    final hive = ReciterHiveManager();
    final stored = json.decode(hive.getDownloadedRecitation());
    if (stored is! Map) return 0;
    var deleted = 0;
    for (final s in surahs) {
      final chapters = stored['${s.reciterId}'];
      if (chapters is! Map || chapters.remove('${s.surahId}') == null) {
        continue;
      }
      if (chapters.isEmpty) stored.remove('${s.reciterId}');
      deleted++;
      try {
        final file = File(s.path);
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (e) {
        Log.w('Could not delete ${s.path}: $e');
      }
    }
    await hive.recitationsBox.put(
      DownloadedRecitationPath,
      json.encode(stored),
    );
    await controller.loadDownloadedRecitations();
    notifyListeners();
    return deleted;
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _history?.removeListener(notifyListeners);
    connectivity.removeListener(notifyListeners);
    progress.dispose();
    position.dispose();
    super.dispose();
  }
}

/// Reads the shared controller: the registered one if the app provides it,
/// otherwise [ListeningController.instance].
extension ListeningControllerContext on BuildContext {
  ListeningController get listening {
    try {
      return Provider.of<ListeningController>(this, listen: false);
    } on ProviderNotFoundException {
      return ListeningController.instance;
    }
  }
}

/// Puts the shared controller in the tree and attaches it to the player.
///
/// While it is on screen it also keeps the Listening data fresh:
/// - it follows the network (and checks again on resume); back online, it
///   reloads what failed (reciters, surah names);
/// - when the app language changes, it reloads the reciter and surah names
///   in the new language (the app's language settings already do, this
///   covers the other ways).
class ListeningScope extends StatefulWidget {
  const ListeningScope({super.key, required this.child});
  final Widget child;

  @override
  State<ListeningScope> createState() => _ListeningScopeState();
}

class _ListeningScopeState extends State<ListeningScope>
    with WidgetsBindingObserver {
  late final ListeningController controller = context.listening;
  bool _wasOffline = false;
  String? _language;

  @override
  void initState() {
    super.initState();
    controller.ensureReady();
    controller.attach(context.read<AudioPlayerProvider>());
    WidgetsBinding.instance.addObserver(this);
    _wasOffline = controller.connectivity.isOffline;
    controller.connectivity
      ..addListener(_connectivityChanged)
      ..watch();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = RecitorsProvider.languageFor(
      Localizations.localeOf(context).languageCode,
    );
    if (language == _language) return;
    _language = language;
    // Not during build: loading notifies the screens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reciters = context.read<RecitorsProvider>();
      // Never loaded yet: the home does the first load.
      if (reciters.language != null && reciters.language != _language) {
        reciters.getReciters(context, language: _language);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) controller.connectivity.refresh();
  }

  void _connectivityChanged() {
    final offline = controller.connectivity.isOffline;
    if (_wasOffline && !offline && mounted) _reload();
    _wasOffline = offline;
  }

  /// Back online: loads again what couldn't load offline.
  void _reload() {
    final reciters = context.read<RecitorsProvider>();
    if (reciters.reciters.isEmpty ||
        reciters.isError ||
        (reciters.language != null && reciters.language != _language)) {
      reciters.getReciters(context, language: _language);
    }
    final recitations = context.read<RecitationsManager>();
    if (recitations.surahs.isEmpty) recitations.initializeSurahs();
  }

  @override
  void dispose() {
    controller.connectivity
      ..removeListener(_connectivityChanged)
      ..unwatch();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<ListeningController>.value(
        value: controller,
        child: widget.child,
      );
}
