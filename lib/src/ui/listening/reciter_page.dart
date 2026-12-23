import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../listening/surah_facts.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/audio_provider.dart';
import '../../providers/download_controller.dart';
import '../../providers/recitation_controller.dart';
import '../../providers/reciters_controller.dart';
import '../../utils/listening_utils/surah_availability.dart';
import '../design/glass.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import '../design/progress_play_button.dart';
import '../design/reciter_photo.dart';
import 'actions.dart';
import 'common.dart';
import 'sheets.dart';
import 'tiles.dart';

/// A reciter's page: header, recitation chip, Download all, surah search
/// and the surahs this recitation provides, then the missing-surahs card.
class ReciterPage extends StatefulWidget {
  const ReciterPage({super.key, required this.group, this.initialRecitation});

  final ReciterGroup group;
  final Reciter? initialRecitation;

  @override
  State<ReciterPage> createState() => _ReciterPageState();
}

class _ReciterPageState extends State<ReciterPage> {
  final _scroll = ScrollController();
  final _query = TextEditingController();
  late Reciter _recitation;

  /// Natural heights of the two headers, measured off screen. The header
  /// collapses from the first to the second as the list scrolls.
  double _expandedHeight = 0;
  double _compactHeight = 0;

  /// The playing surah's row, to bring it into view on opening.
  final _currentRow = GlobalKey();
  List<SurahModel> _shown = const [];
  bool _revealedCurrent = false;

  @override
  void initState() {
    super.initState();
    final chosen = context.listening.chosenRecitationId(
      widget.group.mainReciterId,
    );
    // Opening the reciter who is playing: their playing recitation, so the
    // playing surah is in the list.
    final playingId = context.read<AudioPlayerProvider>().playingRecitor?.id;
    _recitation =
        widget.initialRecitation ??
        (playingId == null ? null : widget.group.recitationById(playingId)) ??
        (chosen == null ? null : widget.group.recitationById(chosen)) ??
        widget.group.primary;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final m = context.read<RecitationsManager>();
      if (m.surahs.isEmpty) m.initializeSurahs();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  /// Scroll it takes to collapse the header.
  double get _collapseRange =>
      (_expandedHeight - _compactHeight).clamp(0.0, double.infinity);

  /// Let go half way: settle fully open or fully collapsed.
  bool _onScrollEnd(ScrollEndNotification n) {
    if (n.depth != 0 || !_scroll.hasClients) return false;
    final position = _scroll.position;
    final offset = position.pixels;
    final range = _collapseRange;
    if (offset <= 0 || offset >= range) return false;
    // A short list that can't scroll the header away: leave it.
    if (offset >= position.maxScrollExtent - 0.5) return false;
    final target =
        offset < range / 2 ? 0.0 : range.clamp(0.0, position.maxScrollExtent);
    Future.microtask(() {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
    return false;
  }

  /// Tapping the compact bar: the list back to the top, which opens the
  /// header with it.
  Future<void> _expandToTop() => _scroll.animateTo(
    0,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  /// Once, when the list first shows: scroll to the surah playing (or
  /// paused) for this recitation. Rows further down aren't built yet, so it
  /// jumps near it by the row height, then lines it up a third of the way
  /// down the list.
  void _revealCurrent() {
    if (_revealedCurrent || _shown.isEmpty) return;
    _revealedCurrent = true;
    final audio = context.read<AudioPlayerProvider>();
    final index = _shown.indexWhere(
      (s) => isCurrentTrack(audio, _recitation, s.id),
    );
    if (index <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      position.jumpTo(
        (index * (_rowExtent() ?? 72.0)).clamp(0.0, position.maxScrollExtent),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final row = _currentRow.currentContext;
        if (!mounted || row == null) return;
        Scrollable.ensureVisible(row, alignment: 0.3);
      });
    });
  }

  /// A row plus its 8px gap, measured from the first row on screen.
  double? _rowExtent() {
    final first = _firstRow.currentContext?.size?.height;
    return first == null ? null : first + 8;
  }

  final _firstRow = GlobalKey();

  Future<void> _pickRecitation() async {
    final picked = await showRecitationSheet(
      context,
      widget.group,
      _recitation,
    );
    if (picked == null || !mounted || picked.id == _recitation.id) return;
    setState(() => _recitation = picked);
    await context.listening.chooseRecitation(
      widget.group.mainReciterId,
      picked.id,
    );
    if (mounted) showListeningToast(context, recitationShortLabel(picked));
  }

  List<SurahModel> _recorded(List<SurahModel> all) =>
      all.where((s) => _recitation.offersSurah(s.id)).toList();

  Future<void> _downloadAll(List<SurahModel> recorded, int have) async {
    final ls = context.ls;
    if (context.listening.connectivity.isOffline) {
      showListeningToast(context, ls.needsConnection);
      return;
    }
    final ok = await showDownloadAllConfirm(
      context,
      count: recorded.length - have,
      reciterName: widget.group.name,
    );
    if (ok && mounted) {
      await context.listening.downloadAll(context, _recitation, recorded);
    }
  }

  Future<void> _cancelBulk(int done, int total) async {
    final ls = context.ls;
    await context.read<DownloadController>().cancelBulkDownloads(
      reciterId: '${_recitation.id}',
    );
    if (mounted) showListeningToast(context, ls.bulkStopped(done, total));
  }

  @override
  Widget build(BuildContext context) {
    final surahs = listeningSurahs(context, listen: true);
    final recorded = _recorded(surahs);
    final downloads = context.watch<DownloadController>();
    final downloadsIndex = context.listening.downloads;
    final have =
        recorded
            .where(
              (s) => downloadsIndex.isDownloaded(
                reciterId: _recitation.id,
                surahId: s.id,
              ),
            )
            .length;
    final bulk = downloads.bulkDownloadStatus('${_recitation.id}');
    final actions = _HeaderActions(
      group: widget.group,
      recitation: _recitation,
      have: have,
      total: recorded.length,
      bulkDone: bulk?.downloadedCount,
      bulkTotal: bulk?.totalSurahs,
      onRecitation: _pickRecitation,
      onDownloadAll: () => _downloadAll(recorded, have),
      onCancelBulk:
          () => _cancelBulk(bulk?.downloadedCount ?? 0, bulk?.totalSurahs ?? 0),
    );
    final expanded = _ExpandedHeader(
      group: widget.group,
      recitation: _recitation,
      actions: actions,
    );
    final compact = _CompactHeader(
      key: const Key('reciter_compact_header'),
      group: widget.group,
      recitation: _recitation,
      actions: actions,
      onTap: _expandToTop,
    );
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // No backdrop of its own: the app's glow and calligraphy show
          // through, as on the home (`app-bg` + `app-pat`).
          // The two headers, laid out off screen to learn their heights.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Offstage(
              child: Column(
                children: [
                  _MeasureHeight(
                    onHeight: (h) => setState(() => _expandedHeight = h),
                    child: expanded,
                  ),
                  _MeasureHeight(
                    onHeight: (h) => setState(() => _compactHeight = h),
                    child: compact,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      GlassIconButton(
                        key: const Key('listening_screen_back'),
                        icon: ListeningIcons.back,
                        size: ListeningTokens.headerIcon,
                        iconSize: 22,
                        semanticLabel: context.ls.back,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const Spacer(),
                      FavouriteButton(group: widget.group, disc: true),
                    ],
                  ),
                ),
                Expanded(
                  child: NotificationListener<ScrollEndNotification>(
                    onNotification: _onScrollEnd,
                    child: CustomScrollView(
                      controller: _scroll,
                      slivers: [
                        // The header follows the scroll: the full one moves
                        // up and fades while the compact bar fades in, so it
                        // opens and closes with the finger.
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _CollapsingHeader(
                            expandedHeight: _expandedHeight,
                            compactHeight: _compactHeight,
                            expanded: expanded,
                            compact: compact,
                          ),
                        ),
                        // `.rp-pin{padding:12px 16px}`: stays under the
                        // header.
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _PinnedBox(
                            height: _searchHeight,
                            child: ListeningSearchBar(
                              key: const Key('reciter_surah_search'),
                              controller: _query,
                              hint: context.ls.searchSurah,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              onChanged: (_) {
                                // The header stays as collapsed as it is.
                                scrollToFirstResult(
                                  _scroll,
                                  offset: _collapseRange,
                                );
                                setState(() {});
                              },
                            ),
                          ),
                        ),
                        // Rows never show behind the pinned header.
                        _ClipUnderPinned(
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              ..._list(context, surahs, recorded),
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  height:
                                      120 +
                                      MediaQuery.paddingOf(context).bottom,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Search bar: 44 plus 12 above and below.
  static const _searchHeight = 68.0;

  List<Widget> _list(
    BuildContext context,
    List<SurahModel> all,
    List<SurahModel> recorded,
  ) {
    final ls = context.ls;
    if (all.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: 8,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder:
                (_, __) => const ListeningSkeleton(height: 64, radius: 16),
          ),
        ),
      ];
    }
    final q = _query.text;
    // Listened to: the rows' look and order change with the connection.
    final offline = context.select<ListeningController, bool>(
      (l) => l.connectivity.isOffline,
    );
    final downloads = context.listening.downloads;
    var hits = recorded.where((s) => surahMatches(s, q)).toList();
    if (offline && q.isEmpty) {
      bool saved(SurahModel s) =>
          downloads.isDownloaded(reciterId: _recitation.id, surahId: s.id);
      hits = [...hits.where(saved), ...hits.where((s) => !saved(s))];
    }
    final missingHits =
        q.isEmpty
            ? const <SurahModel>[]
            : [
              for (final id in _recitation.missingSurahIds)
                if (surahById(all, id) case final s? when surahMatches(s, q)) s,
            ];
    // Under a search the card shows only when no recorded surah matches.
    final showMissing =
        _recitation.hasMissingSurahs &&
        (q.isEmpty || (hits.isEmpty && missingHits.isNotEmpty));
    if (hits.isEmpty && !showMissing) {
      return [
        SliverToBoxAdapter(
          // Inside `.rp-sec{padding:2px 16px 0}`.
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: ListeningNoHit(
              title: ls.noSurahMatches(q),
              sub: ls.noSurahMatchesSub,
            ),
          ),
        ),
      ];
    }
    final audio = context.watch<AudioPlayerProvider>();
    _shown = q.isEmpty ? hits : const [];
    _revealCurrent();
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
        sliver: SliverList.separated(
          itemCount: hits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final s = hits[i];
            final current = isCurrentTrack(audio, _recitation, s.id);
            final tile = ListeningSurahTile(
              reciterPage: true,
              key: Key('reciter_surah_${s.id}'),
              surah: s,
              subtitle: ls.versesCount(surahVerseCount(s.id)),
              isCurrent: current,
              isPlaying: current && audio.isPlaying,
              dimmed: !canPlay(context, _recitation, s.id),
              onTap: () => playOrOpen(context, _recitation, s),
              onPlayPause: () => togglePlay(context, _recitation, s),
              download: SurahDownloadControl(reciter: _recitation, surah: s),
            );
            return KeyedSubtree(
              key:
                  current
                      ? _currentRow
                      : i == 0
                      ? _firstRow
                      : null,
              child: tile,
            );
          },
        ),
      ),
      if (showMissing)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverToBoxAdapter(
            child: MissingSurahsCard(
              reciter: _recitation,
              query: q,
              missingHits: missingHits,
            ),
          ),
        ),
    ];
  }
}

/// The pinned surah search (`.rp-pin`): no fill of its own.
/// Recitation chip, Download all and the bulk progress, in both header
/// layouts.
class _HeaderActions {
  const _HeaderActions({
    required this.group,
    required this.recitation,
    required this.have,
    required this.total,
    required this.bulkDone,
    required this.bulkTotal,
    required this.onRecitation,
    required this.onDownloadAll,
    required this.onCancelBulk,
  });

  final ReciterGroup group;
  final Reciter recitation;
  final int have;
  final int total;
  final int? bulkDone;
  final int? bulkTotal;
  final VoidCallback onRecitation;
  final VoidCallback onDownloadAll;
  final VoidCallback onCancelBulk;

  bool get bulkRunning => bulkTotal != null && bulkTotal! > 0;
  bool get allSaved => total > 0 && have >= total;
}

class _ExpandedHeader extends StatelessWidget {
  const _ExpandedHeader({
    required this.group,
    required this.recitation,
    required this.actions,
  });

  final ReciterGroup group;
  final Reciter recitation;
  final _HeaderActions actions;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    // With several recitations the chip names the recitation, so the line
    // under the name is hidden (`.rp-mosline{display:none}`).
    final sub =
        group.hasSeveralRecitations ? '' : recitationLongLabel(recitation);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.raise,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x8C1E0A3C),
                  // CSS blur 30.
                  blurRadius: 25.1,
                  offset: Offset(0, 12),
                  spreadRadius: -14,
                ),
              ],
            ),
            child: ReciterPhoto(mainReciterId: group.mainReciterId, size: 104),
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              group.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 24,
                height: 1.2,
                letterSpacing: -0.24,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.ink3),
            ),
          ],
          const SizedBox(height: 16),
          _ActionsRow(group: group, recitation: recitation, actions: actions),
        ],
      ),
    );
  }
}

/// The recitation chip and Download all (or the bulk progress). Two pills
/// share a row up to 360 wide (padding 14): Download all at its content
/// width, the chip in the rest; the bulk progress half and half (`flex:1`).
/// One alone sizes to its content with padding 20 (`.rp-acts>:only-child`).
class _ActionsRow extends StatelessWidget {
  const _ActionsRow({
    required this.group,
    required this.recitation,
    required this.actions,
  });

  final ReciterGroup group;
  final Reciter recitation;
  final _HeaderActions actions;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    final chip = group.hasSeveralRecitations;
    final download =
        actions.bulkRunning || (!actions.allSaved && actions.total > 0);
    final two = chip && download;
    // With the recitation chip the row is 360 wide and every pill stretches
    // with 14 padding (`.rp-acts:has(.rp-mos)`), even the chip alone.
    final pad = chip ? 14.0 : 20.0;
    final pills = <Widget>[
      if (chip)
        _HeaderPill(
          key: const Key('reciter_recitation_chip'),
          label: ls.changeRecitation(recitationShortLabel(recitation)),
          onTap: actions.onRecitation,
          padding: pad,
          children: [
            Flexible(
              child: Text(
                recitationShortLabel(recitation),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Icon(ListeningIcons.arrowDown, size: 18, color: c.accent),
          ],
        ),
      if (actions.bulkRunning)
        _BulkPill(actions: actions, stretch: two)
      else if (download)
        _HeaderPill(
          key: const Key('reciter_download_all'),
          label: ls.downloadAll,
          onTap: actions.onDownloadAll,
          padding: pad,
          children: [
            Flexible(
              child: Text(ls.downloadAll, overflow: TextOverflow.ellipsis),
            ),
            if (actions.have > 0) ...[
              const SizedBox(width: 8),
              Text(
                '${actions.have}/${actions.total}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.ink3,
                ),
              ),
            ],
            const SizedBox(width: 8),
            Icon(ListeningIcons.download, size: 18, color: c.accent),
          ],
        ),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    if (!two && !chip) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: pills.single,
      );
    }
    if (!two) {
      return SizedBox(
        width: 360,
        child: Row(children: [Expanded(child: pills.single)]),
      );
    }
    if (!actions.bulkRunning) {
      // Download all takes the width its label, count ("4/114") and icon
      // need, up to 60% of the row; the recitation chip, which shortens its
      // label with "…", gets the rest. Half each cut "Download all" once a
      // count showed.
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: LayoutBuilder(
          builder:
              (context, box) => Row(
                children: [
                  Expanded(child: pills[0]),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
                    child: pills[1],
                  ),
                ],
              ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Row(
        children: [
          Expanded(child: pills[0]),
          const SizedBox(width: 8),
          Expanded(child: pills[1]),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    super.key,
    required this.label,
    required this.onTap,
    required this.children,
    this.padding = 20,
  });

  final String label;
  final VoidCallback onTap;
  final List<Widget> children;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: c.tint12,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 40,
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.ink,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BulkPill extends StatelessWidget {
  const _BulkPill({required this.actions, this.stretch = false});
  final _HeaderActions actions;
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final done = actions.bulkDone ?? 0;
    final total = actions.bulkTotal ?? 0;
    final pct = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Container(
      key: const Key('reciter_bulk_progress'),
      height: 40,
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: c.tint12,
        shape: const StadiumBorder(),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            // `.b2-fill{transition:width .35s cubic-bezier(.16,1,.3,1)}`
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 350),
              curve: const Cubic(.16, 1, .3, 1),
              alignment: AlignmentDirectional.centerStart,
              widthFactor: pct,
              child: ColoredBox(color: c.tint22),
            ),
          ),
          // As wide as its content, at least 168 alone (`min-width`), the
          // count at the start and the disc at the end (`space-between`).
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: stretch ? 0 : 168),
              child: Padding(
                // `padding-inline: 20px 8px; gap: 8px` (the 28px disc sits in a
                // 40px tap box, hence end 2 and gap 2).
                padding: const EdgeInsetsDirectional.only(start: 20, end: 2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      label: context.ls.downloadingPercent((pct * 100).round()),
                      excludeSemantics: true,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '$done',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                            TextSpan(text: '/$total'),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: c.ink2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    _CancelDisc(onTap: actions.onCancelBulk),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CancelDisc extends StatelessWidget {
  const _CancelDisc({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      label: context.ls.cancel,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('reciter_bulk_cancel'),
        onTap: onTap,
        radius: 20,
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.bg),
              child: Icon(ListeningIcons.close, size: 9, color: c.ink2),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactHeader extends StatelessWidget {
  const _CompactHeader({
    super.key,
    required this.group,
    required this.recitation,
    required this.actions,
    required this.onTap,
  });

  final ReciterGroup group;
  final Reciter recitation;
  final _HeaderActions actions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    Widget? end;
    if (actions.bulkRunning) {
      final done = actions.bulkDone ?? 0;
      final total = actions.bulkTotal ?? 1;
      end = Semantics(
        button: true,
        label: ls.cancel,
        excludeSemantics: true,
        child: InkResponse(
          onTap: actions.onCancelBulk,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // `.bulk-ring` (26px ring in a 36px box), then the 28px
                  // cancel disc, 4px apart.
                  SizedBox.square(
                    dimension: 36,
                    child: Center(
                      // 26px SVG, viewBox 22, r 9, stroke 2.4: a 24px ring
                      // with a 2.84px stroke.
                      child: SizedBox.square(
                        dimension: 24,
                        child: CustomPaint(
                          painter: ProgressRingPainter(
                            progress: total == 0 ? 0 : done / total,
                            color: c.accent,
                            trackColor: c.tint22,
                            strokeWidth: 2.84,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.bg,
                    ),
                    child: Icon(ListeningIcons.close, size: 9, color: c.ink2),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else if (!actions.allSaved && actions.total > 0) {
      end = Semantics(
        button: true,
        label: ls.downloadAll,
        excludeSemantics: true,
        child: InkResponse(
          key: const Key('reciter_download_all_compact'),
          onTap: actions.onDownloadAll,
          radius: 22,
          // `.rp-head.compact .rp-btn{width:36px}`: a 36px footprint.
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.tint12),
            child: Icon(ListeningIcons.download, size: 16, color: c.accent),
          ),
        ),
      );
    }
    // `.rp-head.compact`: `--glass` over an 18px blur, a `tint-2` edge and
    // a soft shadow.
    final radius = BorderRadius.circular(18);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x801E0A3C),
              offset: Offset(0, 8),
              // CSS blur 20.
              blurRadius: 16.5,
              spreadRadius: -16,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Material(
              color: c.glass,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: c.tint12),
              ),
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(
                  // `padding: 8px 10px` inside a 1px border.
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: c.hair, spreadRadius: 1),
                          ],
                        ),
                        child: ReciterPhoto(
                          mainReciterId: group.mainReciterId,
                          size: 44,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.2,
                                letterSpacing: -0.16,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              group.hasSeveralRecitations
                                  ? recitationShortLabel(recitation)
                                  : recitationLongLabel(recitation),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: c.ink3),
                            ),
                          ],
                        ),
                      ),
                      if (end != null) ...[const SizedBox(width: 12), end],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Can't find a surah?" card at the end of a partial reciter's list.
class MissingSurahsCard extends StatelessWidget {
  const MissingSurahsCard({
    super.key,
    required this.reciter,
    required this.query,
    required this.missingHits,
  });

  final Reciter reciter;
  final String query;

  /// Unrecorded surahs that match [query] (empty without a query).
  final List<SurahModel> missingHits;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    final reciters = context.select<RecitorsProvider, List<Reciter>>(
      (p) => p.reciters,
    );
    final index = context.listening.surahIndex(reciters);
    final one = missingHits.length == 1 ? missingHits.first : null;

    late final String title;
    late final String sub;
    late final String cta;
    late final List<int> faces;
    late final int others;
    if (one != null) {
      final list = <int>[];
      for (final r in index.recitersFor(one.id)) {
        final id = r.mainReciterId;
        if (id != null && id != reciter.mainReciterId && !list.contains(id)) {
          list.add(id);
        }
      }
      faces = list;
      others = list.length;
      title = ls.missingOneTitle((one.name ?? '').trim());
      sub = ls.missingOneSub(others);
      cta = ls.missingOneCta;
    } else {
      faces = index.avatarIdsForMissing(reciter, limit: 3);
      others = index.otherReciterCountForMissing(reciter);
      if (query.isEmpty) {
        title = ls.missingCardTitle;
        sub = ls.missingCardSub(reciter.missingSurahIds.length);
      } else {
        title = ls.missingManyTitle(missingHits.length);
        sub = ls.missingManySub;
      }
      cta = ls.missingCardCta;
    }

    return Semantics(
      button: true,
      label: '$title. $sub',
      excludeSemantics: true,
      child: Material(
        color: c.raise,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ListeningTokens.radiusCard),
          side: BorderSide(color: c.tint12),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('missing_surahs_card'),
          onTap:
              () =>
                  one != null
                      ? showMissingSurahsSheet(context, reciter, surah: one)
                      : showMissingSurahsSheet(context, reciter, query: query),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: c.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.tint12)),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 10, 10),
                  child: Row(
                    children: [
                      if (faces.isNotEmpty)
                        ReciterAvatarStack(
                          mainReciterIds: faces,
                          total: others,
                          size: 28,
                        ),
                      const Spacer(),
                      Container(
                        height: 36,
                        padding: const EdgeInsetsDirectional.only(
                          start: 14,
                          end: 10,
                        ),
                        decoration: ShapeDecoration(
                          color: c.accent,
                          shape: const StadiumBorder(),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              cta,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.onAccent,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              ListeningIcons.forward,
                              size: 16,
                              color: c.onAccent,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------ collapsing header

/// The reciter header, pinned: the full header ([expanded]) at rest, the
/// compact bar ([compact]) once scrolled by the difference of their heights.
/// In between it follows the scroll: the full header moves up with the list
/// and fades out over the first half, the compact bar fades in over the
/// second.
class _CollapsingHeader extends SliverPersistentHeaderDelegate {
  _CollapsingHeader({
    required this.expandedHeight,
    required this.compactHeight,
    required this.expanded,
    required this.compact,
  });

  final double expandedHeight;
  final double compactHeight;
  final Widget expanded;
  final Widget compact;

  @override
  double get maxExtent => math.max(expandedHeight, minExtent);

  @override
  double get minExtent => compactHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = maxExtent - minExtent;
    // Not measured yet: the full header, as it opens.
    final t = range <= 0 ? 0.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    // One after the other, never both half drawn over each other.
    final full = (1 - t * 2).clamp(0.0, 1.0);
    final bar = (t * 2 - 1).clamp(0.0, 1.0);
    return ClipRect(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (full > 0)
            Positioned(
              top: -shrinkOffset.clamp(0.0, range),
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: full < 0.5,
                child: Opacity(opacity: full, child: expanded),
              ),
            ),
          if (bar > 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: bar < 0.5,
                child: Opacity(
                  opacity: bar,
                  child: Transform.translate(
                    offset: Offset(0, (1 - bar) * -6),
                    child: compact,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(_CollapsingHeader old) => true;
}

/// A pinned box of a fixed height.
class _PinnedBox extends SliverPersistentHeaderDelegate {
  _PinnedBox({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get maxExtent => height;

  @override
  double get minExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      child;

  @override
  bool shouldRebuild(_PinnedBox old) => true;
}

/// Reports its child's height after layout, when it changes.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onHeight);

  ValueChanged<double> onHeight;
  double? _reported;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _reported) return;
    _reported = height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(height));
  }
}

/// Clips its sliver below the pinned headers over it, so rows scrolling up
/// disappear under the header instead of showing around it.
class _ClipUnderPinned extends SingleChildRenderObjectWidget {
  const _ClipUnderPinned({required Widget sliver}) : super(child: sliver);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderClipUnderPinned();
}

class _RenderClipUnderPinned extends RenderProxySliver {
  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void paint(PaintingContext context, Offset offset) {
    final overlap = constraints.overlap;
    if (overlap <= 0 || !geometry!.visible) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Rect.fromLTRB(
        0,
        overlap,
        constraints.crossAxisExtent,
        math.max(overlap, geometry!.paintExtent),
      ),
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  bool hitTest(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      mainAxisPosition >= constraints.overlap &&
      super.hitTest(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      );

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
