import 'dart:ui' as ui;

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
  DateTime _lastSwitch = DateTime(0);
  late Reciter _recitation;

  @override
  void initState() {
    super.initState();
    final chosen = context.listening.chosenRecitationId(
      widget.group.mainReciterId,
    );
    _recitation =
        widget.initialRecitation ??
        (chosen == null ? null : widget.group.recitationById(chosen)) ??
        widget.group.primary;
    _scroll.addListener(_onScroll);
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

  void _onScroll() {
    final offset = _scroll.offset;
    final now = DateTime.now();
    if (now.difference(_lastSwitch) < const Duration(milliseconds: 220)) {
      return;
    }
    if (!_compact && offset > 56) {
      setState(() => _compact = true);
      _lastSwitch = now;
    } else if (_compact && offset < 4) {
      setState(() => _compact = false);
      _lastSwitch = now;
    }
  }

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
          _BlurredBackdrop(mainReciterId: widget.group.mainReciterId),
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
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  transitionBuilder:
                      (child, a) => FadeTransition(
                        opacity: a,
                        child: SizeTransition(sizeFactor: a, child: child),
                      ),
                  child:
                      _compact
                          ? _CompactHeader(
                            key: const Key('reciter_compact_header'),
                            group: widget.group,
                            recitation: _recitation,
                            actions: actions,
                            onTap: () {
                              _scroll.animateTo(
                                0,
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOut,
                              );
                            },
                          )
                          : const SizedBox(width: double.infinity),
                ),
                Expanded(
                  child: CustomScrollView(
                    controller: _scroll,
                    slivers: [
                      SliverToBoxAdapter(
                        child: _ExpandedHeader(
                          group: widget.group,
                          recitation: _recitation,
                          actions: actions,
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _SearchDelegate(
                          color: Theme.of(context).colorScheme.surface,
                          child: ListeningSearchBar(
                            key: const Key('reciter_surah_search'),
                            controller: _query,
                            hint: context.ls.searchSurah,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                      ..._list(context, surahs, recorded),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 120 + MediaQuery.paddingOf(context).bottom,
                        ),
                      ),
                    ],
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
    final showMissing =
        _recitation.hasMissingSurahs && (q.isEmpty || missingHits.isNotEmpty);
    if (hits.isEmpty && !showMissing) {
      return [
        SliverToBoxAdapter(
          child: ListeningNoHit(
            title: ls.noSurahMatches(q),
            sub: ls.noSurahMatchesSub,
          ),
        ),
      ];
    }
    final audio = context.watch<AudioPlayerProvider>();
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: hits.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, i) {
            final s = hits[i];
            final current = isCurrentTrack(audio, _recitation, s.id);
            return ListeningSurahTile(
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
          },
        ),
      ),
      if (showMissing)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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

class _SearchDelegate extends SliverPersistentHeaderDelegate {
  _SearchDelegate({required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  double get minExtent => 68;
  @override
  double get maxExtent => 68;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(color: overlaps ? color : Colors.transparent, child: child);

  @override
  bool shouldRebuild(_SearchDelegate old) =>
      old.child != child || old.color != color;
}

class _BlurredBackdrop extends StatelessWidget {
  const _BlurredBackdrop({required this.mainReciterId});
  final int? mainReciterId;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: 280,
      child: IgnorePointer(
        child: ShaderMask(
          shaderCallback:
              (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.transparent],
              ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: Opacity(
            opacity: 0.5,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: ReciterPhoto(
                mainReciterId: mainReciterId,
                size: 280,
                square: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
    final ls = context.ls;
    final sub =
        group.hasSeveralRecitations
            ? recitationShortLabel(recitation)
            : recitationLongLabel(recitation);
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
                  color: Color(0x40000000),
                  blurRadius: 30,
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                if (group.hasSeveralRecitations)
                  _HeaderPill(
                    key: const Key('reciter_recitation_chip'),
                    label: ls.changeRecitation(
                      recitationShortLabel(recitation),
                    ),
                    onTap: actions.onRecitation,
                    children: [
                      Flexible(
                        child: Text(
                          recitationShortLabel(recitation),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(ListeningIcons.arrowDown, size: 18, color: c.accent),
                    ],
                  ),
                if (actions.bulkRunning)
                  _BulkPill(actions: actions)
                else if (!actions.allSaved && actions.total > 0)
                  _HeaderPill(
                    key: const Key('reciter_download_all'),
                    label: ls.downloadAll,
                    onTap: actions.onDownloadAll,
                    children: [
                      Icon(ListeningIcons.download, size: 17, color: c.accent),
                      const SizedBox(width: 6),
                      Text(ls.downloadAll),
                      if (actions.have > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${actions.have}/${actions.total}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: c.ink3,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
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
  });

  final String label;
  final VoidCallback onTap;
  final List<Widget> children;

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
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.accent,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ),
        ),
      ),
    );
  }
}

class _BulkPill extends StatelessWidget {
  const _BulkPill({required this.actions});
  final _HeaderActions actions;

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
            child: FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: pct,
              child: ColoredBox(color: c.tint22),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  label: context.ls.downloadingPercent((pct * 100).round()),
                  excludeSemantics: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$done',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: '/$total'),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: c.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _CancelDisc(onTap: actions.onCancelBulk),
              ],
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
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).colorScheme.surface,
              ),
              child: Icon(ListeningIcons.close, size: 12, color: c.ink),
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
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: SizedBox.square(
                dimension: 26,
                child: CustomPaint(
                  painter: ProgressRingPainter(
                    progress: total == 0 ? 0 : done / total,
                    color: c.accent,
                    trackColor: c.tint22,
                    strokeWidth: 2.4,
                  ),
                  child: Icon(ListeningIcons.close, size: 10, color: c.accent),
                ),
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
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.tint12,
                ),
                child: Icon(ListeningIcons.download, size: 17, color: c.accent),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GlassSurface(
        borderRadius: BorderRadius.circular(18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.tint12),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  ReciterPhoto(mainReciterId: group.mainReciterId, size: 44),
                  const SizedBox(width: 10),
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
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        Text(
                          recitationShortLabel(recitation),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: c.ink3),
                        ),
                      ],
                    ),
                  ),
                  if (end != null) end,
                ],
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
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(sub, style: TextStyle(fontSize: 13, color: c.ink3)),
                  ],
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.tint12)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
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
                          end: 8,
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
                            const SizedBox(width: 2),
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
