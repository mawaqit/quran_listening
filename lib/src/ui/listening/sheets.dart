import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../listening/surah_facts.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/favorite_reciter.dart';
import '../../providers/reciters_controller.dart';
import '../../utils/listening_utils/surah_availability.dart';
import '../design/listening_icons.dart';
import '../design/list_fade.dart';
import '../design/listening_tokens.dart';
import '../design/reciter_photo.dart';
import 'actions.dart';
import 'common.dart';
import 'player.dart';
import 'tiles.dart';

/// Sheet listing the surahs [reciter] did not record (step 1), each opening
/// the other reciters of that surah (step 2). [query] pre-filters step 1;
/// [surah] opens straight on step 2 with a back button.
Future<void> showMissingSurahsSheet(
  BuildContext context,
  Reciter reciter, {
  String query = '',
  SurahModel? surah,
}) {
  final host = context;
  final controller = context.listening;
  return showListeningSheet<void>(
    context,
    toEdge: true,
    builder:
        (_) => ChangeNotifierProvider<ListeningController>.value(
          value: controller,
          child: _MissingSheet(
            host: host,
            reciter: reciter,
            initialQuery: query,
            initialSurah: surah,
            backToList: surah != null,
          ),
        ),
  );
}

/// The player's reciter tile: other reciters of [surah], no back button.
Future<void> showChangeReciterSheet(
  BuildContext context,
  SurahModel surah,
  Reciter current,
) {
  final host = context;
  final controller = context.listening;
  return showListeningSheet<void>(
    context,
    toEdge: true,
    builder:
        (_) => ChangeNotifierProvider<ListeningController>.value(
          value: controller,
          child: _MissingSheet(
            host: host,
            reciter: current,
            initialSurah: surah,
            backToList: false,
          ),
        ),
  );
}

class _MissingSheet extends StatefulWidget {
  const _MissingSheet({
    required this.host,
    required this.reciter,
    this.initialQuery = '',
    this.initialSurah,
    required this.backToList,
  });

  final BuildContext host;
  final Reciter reciter;
  final String initialQuery;
  final SurahModel? initialSurah;

  /// Step 2 shows a back button to the list.
  final bool backToList;

  @override
  State<_MissingSheet> createState() => _MissingSheetState();
}

class _MissingSheetState extends State<_MissingSheet> {
  /// The list of the step showing.
  final _scroll = ScrollController();
  late final TextEditingController _listQuery = TextEditingController(
    text: widget.initialQuery,
  );
  final TextEditingController _reciterQuery = TextEditingController();
  late SurahModel? _surah = widget.initialSurah;

  @override
  void dispose() {
    _scroll.dispose();
    _listQuery.dispose();
    _reciterQuery.dispose();
    super.dispose();
  }

  Future<void> _playWith(Reciter reciter, SurahModel surah) async {
    // Offline and not saved: stay here, where another one can be picked.
    if (!canPlay(context, reciter, surah.id)) {
      showListeningToast(context, context.ls.needsConnection);
      return;
    }
    final host = widget.host;
    Navigator.of(context).pop();
    if (!host.mounted) return;
    final started = await play(host, reciter, surah);
    if (started && host.mounted) await showFullPlayer(host);
  }

  /// The sheet fits its content and goes full height while searching
  /// (`.sheet.full`).
  bool get _full =>
      (_surah == null ? _listQuery : _reciterQuery).text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    // The same widget either way: another one would rebuild the search field,
    // which closes the keyboard.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: _full ? double.infinity : 0),
      child: _surah == null ? _step1(context) : _step2(context, _surah!),
    );
  }

  Widget _step1(BuildContext context) {
    final ls = context.ls;
    final c = ListeningColors.of(context);
    final surahs = listeningSurahs(context, listen: true);
    final reciters = context.select<RecitorsProvider, List<Reciter>>(
      (p) => p.reciters,
    );
    // Rebuilds the rows when the connection changes: [canPlay] only reads it.
    context.select<ListeningController, bool>((l) => l.connectivity.isOffline);
    final index = context.listening.surahIndex(reciters);
    final missing = [
      for (final id in widget.reciter.missingSurahIds)
        if (surahById(surahs, id) case final s?) s,
    ];
    final q = _listQuery.text;
    final shown = missing.where((s) => surahMatches(s, q)).toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListeningSheetHeader(
          title: ls.missingSheetTitle,
          sub: Text.rich(
            _boldName(
              ls.missingSheetSub(missing.length, '\u0000'),
              widget.reciter.reciterName,
              TextStyle(color: c.ink2, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        ListeningSearchBar(
          controller: _listQuery,
          hint: ls.searchSurah,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          onChanged: (_) {
            scrollToFirstResult(_scroll);
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        Flexible(
          child: ListeningListFade(
            child:
                shown.isEmpty
                    ? ListeningNoHit(
                      title: ls.noSurahMatches(q),
                      sub: ls.noSurahMatchesSub,
                    )
                    : ListView.separated(
                      controller: _scroll,
                      shrinkWrap: !_full,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        12 + listeningSheetBottom(context),
                      ),
                      itemCount: shown.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final s = shown[i];
                        final best = index.bestFor(
                          s.id,
                          exceptMainReciterId: widget.reciter.mainReciterId,
                        );
                        return ListeningSurahTile(
                          key: Key('missing_surah_${s.id}'),
                          surah: s,
                          subtitle: ls.versesCount(surahVerseCount(s.id)),
                          dimmed: best == null || !canPlay(context, best, s.id),
                          onTap: () {
                            if (best == null) return;
                            _playWith(best, s);
                          },
                        );
                      },
                    ),
          ),
        ),
      ],
    );
  }

  Widget _step2(BuildContext context, SurahModel surah) {
    final ls = context.ls;
    final reciters = context.select<RecitorsProvider, List<Reciter>>(
      (p) => p.reciters,
    );
    final favourites = context.watch<FavoriteReciter>().favoriteReciterUuids;
    final index = context.listening.surahIndex(reciters);
    // Rebuilds the rows when the connection changes: [canPlay] only reads it.
    context.select<ListeningController, bool>((l) => l.connectivity.isOffline);
    bool playable(Reciter r) => canPlay(context, r, surah.id);
    // Offline, a saved recitation stands for its reciter.
    final recitations = index
        .otherRecitersFor(
          surah.id,
          exceptReciterId: widget.reciter.id,
          exceptMainReciterId: widget.reciter.mainReciterId,
        )
        .sortedBy<num>((r) => playable(r) ? 0 : 1);
    final seen = <int>{};
    final others = <Reciter>[
      for (final r in recitations)
        if (seen.add(r.mainReciterId ?? -r.id)) r,
    ];
    bool fav(Reciter r) => favourites.contains('${r.id}');
    others.sort((a, b) {
      // What can play first, as on the reciter page.
      final p = (playable(a) ? 0 : 1).compareTo(playable(b) ? 0 : 1);
      if (p != 0) return p;
      final f = (fav(a) ? 0 : 1).compareTo(fav(b) ? 0 : 1);
      if (f != 0) return f;
      return reciterSortKey(
        a.reciterName,
      ).compareTo(reciterSortKey(b.reciterName));
    });
    final q = _reciterQuery.text;
    final list = searchReciters(others, q, (r) => [r.reciterName]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListeningSheetHeader(
          title: surahTitle(surah),
          // While searching, the matches, like the Reciters list.
          sub: Text(
            ls.recitersCount(q.trim().isEmpty ? others.length : list.length),
          ),
          onBack:
              widget.backToList || widget.initialSurah == null
                  ? () => setState(() {
                    _surah = null;
                    _reciterQuery.clear();
                  })
                  : null,
        ),
        ListeningSearchBar(
          controller: _reciterQuery,
          hint: ls.searchReciters,
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          onChanged: (_) {
            scrollToFirstResult(_scroll);
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        Flexible(
          child: ListeningListFade(
            child:
                list.isEmpty
                    ? ListeningNoHit(
                      title: ls.noReciterMatches(q),
                      sub: ls.noReciterMatchesSub,
                    )
                    : ListView.separated(
                      controller: _scroll,
                      shrinkWrap: !_full,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        12 + listeningSheetBottom(context),
                      ),
                      itemCount: list.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder:
                          (context, i) => _ReciterTile(
                            reciter: list[i],
                            dimmed: !playable(list[i]),
                            onTap: () => _playWith(list[i], surah),
                          ),
                    ),
          ),
        ),
      ],
    );
  }
}

/// Puts [name] in [nameStyle] where [template] has the \u0000 marker.
TextSpan _boldName(String template, String name, TextStyle nameStyle) {
  final parts = template.split('\u0000');
  return TextSpan(
    children: [
      TextSpan(text: parts.first),
      if (parts.length > 1) ...[
        TextSpan(text: name, style: nameStyle),
        TextSpan(text: parts.sublist(1).join()),
      ],
    ],
  );
}

class _ReciterTile extends StatelessWidget {
  const _ReciterTile({
    required this.reciter,
    required this.onTap,
    this.dimmed = false,
  });
  final Reciter reciter;

  /// Can't play now, like [ListeningSurahTile.dimmed].
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: c.raise,
        borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
        child: InkWell(
          key: Key('other_reciter_${reciter.id}'),
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          onTap: onTap,
          // `.rtile .rt-main`: min 64, padding 8 12 8 10 (+4 end), photo 48
          // with a hairline ring, text gap 2.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 16, 8),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: c.hair, spreadRadius: 1)],
                    ),
                    child: ReciterPhoto(
                      mainReciterId: reciter.mainReciterId,
                      size: 48,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reciter.reciterName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          recitationLongLabel(reciter),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.ink3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------- recitation sheet

/// Radio list of a reciter's recitations. Returns the picked one.
Future<Reciter?> showRecitationSheet(
  BuildContext context,
  ReciterGroup group,
  Reciter current,
) {
  return showListeningSheet<Reciter>(
    context,
    builder: (context) => _RecitationSheet(group: group, current: current),
  );
}

class _RecitationSheet extends StatelessWidget {
  const _RecitationSheet({required this.group, required this.current});
  final ReciterGroup group;
  final Reciter current;

  String? _explanation(ListeningStrings ls) {
    final labels = group.recitations.map(recitationShortLabel).toList();
    final riwayat = labels.map((l) => l.split(' · ').first).toSet();
    final mujawwad = labels.any((l) => l.toLowerCase().contains('mujawwad'));
    if (mujawwad && riwayat.length > 1) {
      return ls.recitationExplainBoth;
    }
    if (mujawwad) {
      return ls.recitationExplainMujawwad;
    }
    if (riwayat.length > 1) {
      return ls.recitationExplainRiwayat;
    }
    return ls.recitationExplainRiwayat;
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    final explain = _explanation(ls);
    return SafeArea(
      top: false,
      bottom: false,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // `.mos-intro{padding:6px 20px 4px}`, `p{margin-top:6px}`.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      ls.chooseRecitation,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                  ),
                  if (explain != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      explain,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: c.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // `.mos-list{gap:8px;padding:14px 16px 10px}`
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Column(
                children: [
                  for (final r in group.recitations) ...[
                    if (r != group.recitations.first) const SizedBox(height: 8),
                    _RecitationRow(
                      reciter: r,
                      selected: r.id == current.id,
                      onTap: () => Navigator.of(context).pop(r),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecitationRow extends StatelessWidget {
  const _RecitationRow({
    required this.reciter,
    required this.selected,
    required this.onTap,
  });

  final Reciter reciter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    final label = recitationShortLabel(reciter);
    final parts = label.split(' · ');
    final riwaya = parts.first;
    final style = parts.length > 1 ? parts[1] : null;
    final isMujawwad = style?.toLowerCase().contains('mujawwad') ?? false;
    final count = reciter.availableSurahCount;
    final countText =
        count == 0 || count >= kTotalQuranSurahs
            ? ls.recitationAllSurahs(kTotalQuranSurahs)
            : ls.recitationSomeSurahs(count, kTotalQuranSurahs);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: '$label, $countText',
      excludeSemantics: true,
      child: Material(
        color: selected ? c.tint12 : c.raise,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          side: BorderSide(
            color: selected ? c.tint22 : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: InkWell(
          key: Key('recitation_${reciter.id}'),
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              riwaya,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            if (style != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isMujawwad ? c.accent : c.tint12,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  style,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.22,
                                    color: isMujawwad ? c.onAccent : c.accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          countText,
                          style: TextStyle(fontSize: 12, color: c.ink3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ListeningCheckCircle(checked: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- confirms

Future<bool> showDownloadAllConfirm(
  BuildContext context, {
  required int count,
  required String reciterName,
}) async {
  final ls = context.ls;
  final ok = await showListeningSheet<bool>(
    context,
    builder:
        (context) => ListeningConfirm(
          icon: ListeningIcons.download,
          title: ls.downloadAllQuestion,
          body: ls.downloadAllBody(count, reciterName),
          confirmLabel: ls.download,
          onConfirm: () => Navigator.of(context).pop(true),
        ),
  );
  return ok ?? false;
}

Future<bool> showDeleteConfirm(
  BuildContext context, {
  required int count,
  required bool all,
}) async {
  final ls = context.ls;
  final ok = await showListeningSheet<bool>(
    context,
    builder:
        (context) => ListeningConfirm(
          icon: ListeningIcons.delete,
          danger: true,
          title: all ? ls.deleteAllQuestion : ls.deleteSelectedQuestion(count),
          body: ls.deleteBody(count),
          confirmLabel: all ? ls.deleteAll : ls.delete,
          onConfirm: () => Navigator.of(context).pop(true),
        ),
  );
  return ok ?? false;
}
