import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/downloads_index.dart';
import '../../listening/listening_controller.dart';
import '../../listening/listening_playback.dart' show ListeningTrack;
import '../../listening/listening_strings.dart';
import '../../listening/surah_facts.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/audio_provider.dart';
import '../../providers/download_controller.dart';
import '../../providers/reciters_controller.dart';
import '../design/glass.dart';
import '../design/list_fade.dart';
import '../design/listening_empty_state.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import 'actions.dart';
import 'common.dart';
import 'sheets.dart';
import 'tiles.dart';

/// True while the Downloads screen shows its Delete bar: the host should
/// hide its navbar then.
final ValueNotifier<bool> listeningHidesNavbar = ValueNotifier(false);

class _Row {
  _Row(this.saved, this.reciter, this.surah);
  final DownloadedSurah saved;
  final Reciter reciter;
  final SurahModel surah;
  String get key => '${saved.reciterId}:${saved.surahId}';
}

/// Every downloaded surah, with search, selection and delete.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  final _scroll = ScrollController();
  final _query = TextEditingController();
  Set<String>? _selected;

  bool get _selecting => _selected != null;

  void _setSelecting(Set<String>? value) {
    final entering = _selected == null && value != null;
    setState(() {
      _selected = value;
      _checkIntro = entering;
    });
    listeningHidesNavbar.value = value != null;
    if (entering) {
      // Only the circles shown as selection starts pop in (`.sel-in`).
      _introTimer?.cancel();
      _introTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _checkIntro = false);
      });
    }
  }

  bool _checkIntro = false;
  Timer? _introTimer;

  @override
  void dispose() {
    _introTimer?.cancel();
    _scroll.dispose();
    _query.dispose();
    listeningHidesNavbar.value = false;
    super.dispose();
  }

  List<_Row> _rows(
    DownloadsIndex index,
    List<Reciter> reciters,
    List<SurahModel> surahs,
  ) {
    final byId = {for (final r in reciters) r.id: r};
    return [
      for (final d in index.surahs.reversed)
        if ((byId[d.reciterId], surahById(surahs, d.surahId)) case (
          final r?,
          final s?,
        ))
          _Row(d, r, s),
    ];
  }

  Future<void> _delete(List<_Row> all) async {
    final ls = context.ls;
    final targets = all.where((r) => _selected!.contains(r.key)).toList();
    // Selection always asks "Delete n surahs?" (prototype `delall`, sel).
    final ok = await showDeleteConfirm(
      context,
      count: targets.length,
      all: false,
    );
    if (!ok || !mounted) return;
    final deleted = await context.listening.deleteDownloads(
      context.read<DownloadController>(),
      targets.map((r) => r.saved),
    );
    if (!mounted) return;
    _setSelecting(null);
    showListeningToast(context, ls.deletedN(deleted));
  }

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    context.watch<DownloadController>();
    final index = context.watch<ListeningController>().downloads;
    final reciters = context.select<RecitorsProvider, List<Reciter>>(
      (p) => p.reciters,
    );
    final surahs = listeningSurahs(context, listen: true);
    final audio = context.watch<AudioPlayerProvider>();
    final all = _rows(index, reciters, surahs);
    final q = _query.text;
    final shown = all.where((r) => surahMatches(r.surah, q)).toList();
    final selected = _selected ?? const <String>{};
    // Select all works on what the search shows.
    final everything =
        shown.isNotEmpty && shown.every((r) => selected.contains(r.key));
    // Playing from here plays on through this list, never other surahs.
    final queue = [for (final r in shown) ListeningTrack(r.reciter, r.surah)];

    final bar =
        _selecting
            ? ListeningScreenBar(
              title:
                  selected.isEmpty
                      ? ls.selectSurahs
                      : ls.nSelected(selected.length),
              leading: GlassIconButton(
                key: const Key('downloads_cancel_select'),
                icon: ListeningIcons.close,
                size: ListeningTokens.headerIcon,
                iconSize: 24,
                semanticLabel: ls.cancel,
                onPressed: () => _setSelecting(null),
              ),
              trailing:
                  shown.isEmpty
                      ? null
                      : ListeningTextButton(
                        key: const Key('downloads_select_all'),
                        label: everything ? ls.deselectAll : ls.selectAll,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        padding: 10,
                        onPressed:
                            () => setState(
                              () =>
                                  _selected =
                                      everything
                                          ? <String>{}
                                          : shown.map((r) => r.key).toSet(),
                            ),
                      ),
            )
            : ListeningScreenBar(
              title: ls.downloads,
              trailing:
                  shown.isEmpty
                      ? null
                      : ListeningTextButton(
                        key: const Key('downloads_select'),
                        label: ls.select,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        padding: 10,
                        onPressed: () => _setSelecting(<String>{}),
                      ),
            );

    Widget body;
    if (all.isEmpty) {
      body = Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: ListeningEmptyState(
            icon: ListeningIcons.download,
            title: ls.downloadsEmpty,
            message: ls.downloadsEmptySub,
            action: ListeningPillButton(
              key: const Key('downloads_browse'),
              label: ls.browseReciters,
              // Back to where Downloads was opened (`data-act="pop"`).
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      );
    } else if (shown.isEmpty) {
      body = ListeningNoHit(
        title: ls.noSurahMatches(q),
        sub: ls.noSurahMatchesSub,
      );
    } else {
      body = ListView.separated(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          16,
          6,
          16,
          (_selecting ? 100 : 120) + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: shown.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final row = shown[i];
          final current = isCurrentTrack(audio, row.reciter, row.surah.id);
          final ticked = _selecting ? selected.contains(row.key) : null;
          void toggle() => setState(() {
            ticked! ? _selected!.remove(row.key) : _selected!.add(row.key);
          });
          return ListeningSurahTile(
            key: Key('download_row_${row.key}'),
            surah: row.surah,
            subtitle: row.reciter.reciterName,
            isCurrent: current,
            isPlaying: current && audio.isPlaying,
            selected: ticked,
            checkIntro: _checkIntro,
            onTap:
                _selecting
                    ? toggle
                    : () => playOrOpen(
                      context,
                      row.reciter,
                      row.surah,
                      queue: queue,
                    ),
            onPlayPause:
                () => togglePlay(context, row.reciter, row.surah, queue: queue),
            onLongPress: _selecting ? null : () => _setSelecting({row.key}),
          );
        },
      );
    }

    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selecting) _setSelecting(null);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  bar,
                  if (all.isNotEmpty)
                    ListeningSearchBar(
                      key: const Key('downloads_search'),
                      controller: _query,
                      hint: ls.searchSurah,
                      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      onChanged: (_) {
                        scrollToFirstResult(_scroll);
                        setState(() {});
                      },
                    ),
                  Expanded(child: ListeningListFade(child: body)),
                ],
              ),
            ),
          ],
        ),
        // Delete shows once something is selected: "Delete all" when every
        // download is, "Delete n" otherwise.
        bottomNavigationBar:
            selected.isNotEmpty
                // `.selbar`: over the list, fading up from the page colour;
                // slides up as selection starts (`sbIn .22s`).
                ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 220),
                  curve: const Cubic(.2, .8, .2, 1),
                  builder:
                      (_, t, child) => FractionalTranslation(
                        translation: Offset(0, t),
                        child: child,
                      ),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          ListeningColors.of(context).bg,
                          ListeningColors.of(context).bg,
                          ListeningColors.of(context).bg.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.7, 1],
                      ),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      14 + _systemBottomInset(context),
                    ),
                    child: ListeningPrimaryButton(
                      key: const Key('downloads_delete'),
                      danger: true,
                      icon: ListeningIcons.delete,
                      label:
                          all.every((r) => selected.contains(r.key))
                              ? ls.deleteAll
                              : ls.deleteN(selected.length),
                      onPressed: () => _delete(all),
                    ),
                  ),
                )
                : null,
      ),
    );
  }
}

/// The phone's own bottom inset (home indicator / gesture bar). The host
/// may have taken it out of [MediaQuery] for its navbar, which is hidden
/// while the Delete bar shows, so read it from the view as well.
double _systemBottomInset(BuildContext context) {
  final view = View.of(context);
  final fromView = view.viewPadding.bottom / view.devicePixelRatio;
  final fromMedia = MediaQuery.paddingOf(context).bottom;
  return fromView > fromMedia ? fromView : fromMedia;
}
