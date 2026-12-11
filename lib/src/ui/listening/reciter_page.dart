import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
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
  bool _compact = false;
  Timer? _switching;
  late Reciter _recitation;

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
    _switching?.cancel();
    _scroll.dispose();
    _query.dispose();
    super.dispose();
  }

  /// Compact past 56px, expanded again below 4px, never mid-animation
  /// (prototype `onRScroll`). Only the user's own scrolling counts: the
  /// header changing size moves the list too, and that must not switch it
  /// back.
  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth != 0) return false;
    final delta = n.scrollDelta ?? 0;
    if (delta > 0) _settleHeader(n.metrics.pixels, down: true);
    if (delta < 0) _settleHeader(n.metrics.pixels, down: false);
    return false;
  }

  void _settleHeader(double offset, {required bool down}) {
    if (_switching?.isActive ?? false) return;
    if (!_compact && down && offset > 56) {
      _setCompact(true);
    } else if (_compact && !down && offset < 4) {
      _setCompact(false);
    }
  }

  void _setCompact(bool compact) {
    setState(() => _compact = compact);
    // No switching back mid-animation. When it ends, catch up with where
    // the list is now: a fling can reach the top during the lock, and no
    // later scroll event would bring the full header back.
    _switching?.cancel();
    _switching = Timer(_headerSwitch, () {
      if (!mounted || !_scroll.hasClients) return;
      final offset = _scroll.offset;
      if (_compact && offset < 4) _setCompact(false);
      if (!_compact && offset > 56) _setCompact(true);
    });
  }

  /// Tapping the compact bar: full header now, list back to the top.
  /// Locked until the scroll ends so it doesn't collapse on the way.
  Future<void> _expandToTop() async {
    _switching?.cancel();
    setState(() => _compact = false);
    final lock = _switching = Timer(const Duration(days: 1), () {});
    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
    if (identical(_switching, lock)) lock.cancel();
  }

  static const _headerSwitch = Duration(milliseconds: 240);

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
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // No backdrop of its own: the app's glow and calligraphy show
          // through, as on the home (`app-bg` + `app-pat`).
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
                // One header slot above the list (`.rp-head`): the new
                // header rises from 6px with a 2% scale and fades in
                // (`setRpCompact`, 240ms). The prototype swaps the height at
                // once; here it glides, by request, with the old header
                // fading out.
                ClipRect(
                  child: AnimatedSize(
                    duration: _headerSwitch,
                    curve: const Cubic(.16, 1, .3, 1),
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: _headerSwitch,
                      switchInCurve: const Cubic(.16, 1, .3, 1),
                      switchOutCurve: Curves.easeIn,
                      layoutBuilder:
                          (current, previous) => Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              // The outgoing header must not size the slot.
                              for (final p in previous)
                                Positioned(top: 0, left: 0, right: 0, child: p),
                              if (current != null) current,
                            ],
                          ),
                      transitionBuilder: (child, a) {
                        final compact =
                            child.key == const ValueKey('compact_slot');
                        return FadeTransition(
                          opacity: a,
                          child: AnimatedBuilder(
                            animation: a,
                            child: child,
                            builder:
                                (context, child) => Transform.translate(
                                  offset: Offset(
                                    0,
                                    (1 - a.value) * (compact ? -6 : 6),
                                  ),
                                  child: Transform.scale(
                                    scale:
                                        1 -
                                        (1 - a.value) *
                                            (compact ? 0.02 : -0.02),
                                    child: child,
                                  ),
                                ),
                          ),
                        );
                      },
                      child:
                          _compact
                              ? KeyedSubtree(
                                key: const ValueKey('compact_slot'),
                                child: _CompactHeader(
                                  key: const Key('reciter_compact_header'),
                                  group: widget.group,
                                  recitation: _recitation,
                                  actions: actions,
                                  onTap: _expandToTop,
                                ),
                              )
                              : KeyedSubtree(
                                key: const ValueKey('expanded_slot'),
                                child: _ExpandedHeader(
                                  group: widget.group,
                                  recitation: _recitation,
                                  actions: actions,
                                ),
                              ),
                    ),
                  ),
                ),
                // `.rp-pin{padding:12px 16px}`: outside the list, so rows
                // never show around it.
                ListeningSearchBar(
                  key: const Key('reciter_surah_search'),
                  controller: _query,
                  hint: context.ls.searchSurah,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                Expanded(
                  // `.rp:has(.rp-head.compact) #rScroll{mask-image:…
                  // transparent 0,#000 18px}`: only under the compact bar.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback:
                        (rect) => LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(_compact ? 0x00000000 : 0xFF000000),
                            const Color(0xFF000000),
                          ],
                          stops: [0, 18 / rect.height],
                        ).createShader(rect),
                    child: NotificationListener<ScrollUpdateNotification>(
                      onNotification: _onScroll,
                      child: CustomScrollView(
                        controller: _scroll,
                        slivers: [
                          ..._list(context, surahs, recorded),
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height:
                                  120 + MediaQuery.paddingOf(context).bottom,
                            ),
                          ),
                        ],
                      ),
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
    final offline = context.listening.connectivity.isOffline;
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
/// share a row up to 360 wide (`flex:1`, padding 14); one alone sizes to
/// its content with padding 20 (`.rp-acts>:only-child`).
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
