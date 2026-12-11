import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../listening/surah_facts.dart';
import '../../providers/audio_provider.dart';
import '../../providers/favorite_reciter.dart';
import '../../providers/reciters_controller.dart';
import '../design/listening_empty_state.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import 'actions.dart';
import '../design/glass.dart';
import 'common.dart';
import 'tiles.dart';

enum ReciterFilter { all, popular, favourites }

/// Every reciter: search, filter chips, the Recent shelf and the A–Z list.
class RecitersIndexScreen extends StatefulWidget {
  const RecitersIndexScreen({
    super.key,
    this.focusSearch = false,
    this.initialFilter = ReciterFilter.all,
  });

  final bool focusSearch;
  final ReciterFilter initialFilter;

  @override
  State<RecitersIndexScreen> createState() => _RecitersIndexScreenState();
}

class _RecitersIndexScreenState extends State<RecitersIndexScreen> {
  final _query = TextEditingController();
  late ReciterFilter _filter = widget.initialFilter;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<ReciterGroup> _sorted(
    List<ReciterGroup> groups,
    List<String> favIds,
    ListeningController controller,
  ) {
    switch (_filter) {
      case ReciterFilter.all:
        return [...groups]..sort(
          (a, b) => reciterSortKey(a.name).compareTo(reciterSortKey(b.name)),
        );
      case ReciterFilter.popular:
        final reciters = groups.expand((g) => g.recitations).toList();
        return controller.suggested(reciters, limit: groups.length);
      case ReciterFilter.favourites:
        final out = <ReciterGroup>[];
        for (final id in favIds) {
          for (final g in groups) {
            if (!out.contains(g) && g.recitations.any((r) => '${r.id}' == id)) {
              out.add(g);
            }
          }
        }
        return out;
    }
  }

  /// Drops the search field's focus first: it would come back with the
  /// keyboard when returning from the reciter page.
  void _open(BuildContext context, ReciterGroup g) {
    FocusManager.instance.primaryFocus?.unfocus();
    openReciter(context, g);
  }

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final controller = context.watch<ListeningController>();
    final provider = context.watch<RecitorsProvider>();
    final groups = controller.groups(provider.reciters);
    final favIds = context.watch<FavoriteReciter>().favoriteReciterUuids;
    final audio = context.watch<AudioPlayerProvider>();
    final loadedMain = audio.playingRecitor?.mainReciterId;
    final q = _query.text.trim();

    final base = _sorted(groups, favIds, controller);
    var shown = base.where((g) => reciterNameMatches(g.name, q)).toList();
    if (shown.isEmpty && q.isNotEmpty) {
      shown =
          base
              .where((g) => reciterNameMatches(g.name, q, loose: true))
              .toList();
    }
    final recent =
        _filter == ReciterFilter.all && q.isEmpty
            ? [
              for (final id in controller.recentMainReciterIds(limit: 8))
                if (groupByMainId(groups, id) case final g?) g,
            ]
            : const <ReciterGroup>[];

    final slivers = <Widget>[];
    if (groups.isEmpty && provider.isLoading) {
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList.separated(
            itemCount: 8,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder:
                (_, __) => const ListeningSkeleton(height: 68, radius: 16),
          ),
        ),
      );
    } else if (groups.isEmpty) {
      slivers.add(
        SliverToBoxAdapter(
          child: ListeningEmptyState(
            icon: ListeningIcons.offline,
            title: ls.recitersError,
            message: ls.recitersErrorSub,
            action: ListeningPillButton(
              label: ls.retry,
              icon: ListeningIcons.refresh,
              onPressed: () => provider.getReciters(context),
            ),
          ),
        ),
      );
    } else {
      if (recent.isNotEmpty) {
        slivers
          ..add(
            SliverToBoxAdapter(
              // Recent's section starts 18px down (`padding-top: 18px`).
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: ListeningSectionHeader(
                  title: ls.recent,
                  action: ListeningTextButton(
                    key: const Key('recent_clear_all'),
                    label: ls.clearAll,
                    onPressed: () {
                      controller.removeFromRecent(
                        recent.map((g) => g.mainReciterId).whereType<int>(),
                      );
                      showListeningToast(context, ls.recentCleared);
                    },
                  ),
                ),
              ),
            ),
          )
          ..add(
            SliverToBoxAdapter(
              child: SizedBox(
                // 8 above, the avatar, 2 below.
                height:
                    10 + ListeningReciterAvatar.extent(context, small: true),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  itemCount: recent.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, i) {
                    final g = recent[i];
                    return ListeningReciterAvatar(
                      group: g,
                      small: true,
                      onTap: () => _open(context, g),
                      onRemove: () {
                        if (g.mainReciterId != null) {
                          controller.removeFromRecent([g.mainReciterId!]);
                        }
                      },
                      removeLabel: ls.removeFromRecent(g.name),
                    );
                  },
                ),
              ),
            ),
          );
      }
      if (_filter == ReciterFilter.favourites && base.isEmpty && q.isEmpty) {
        slivers.add(
          SliverToBoxAdapter(
            // Inside `.sec{padding:16px 16px 0}`.
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: ListeningEmptyState(
                icon: ListeningIcons.favouriteOutline,
                // The Material heart is wider than the prototype's: 20 ≈ 26.
                iconSize: 20,
                ringed: true,
                title: ls.noFavouriteReciters,
                message: ls.noFavouriteRecitersSub,
                action: ListeningPillButton(
                  key: const Key('browse_all_reciters'),
                  label: ls.browseAllReciters,
                  onPressed: () => setState(() => _filter = ReciterFilter.all),
                ),
              ),
            ),
          ),
        );
      } else if (shown.isEmpty) {
        slivers.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: ListeningNoHit(
                title: ls.noReciterMatches(q),
                sub: ls.noReciterMatchesSub,
              ),
            ),
          ),
        );
      } else {
        final title =
            q.isNotEmpty
                ? ls.recitersCount(shown.length)
                : switch (_filter) {
                  ReciterFilter.all => ls.allReciters,
                  ReciterFilter.popular => ls.mostPopular,
                  ReciterFilter.favourites => ls.yourFavourites,
                };
        slivers
          ..add(
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(
                  top: q.isEmpty && _filter == ReciterFilter.all ? 6 : 0,
                ),
                child: ListeningSectionHeader(
                  title: title,
                  count: q.isEmpty ? shown.length : null,
                ),
              ),
            ),
          )
          ..add(
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.separated(
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final g = shown[i];
                  return ListeningReciterRow(
                    group: g,
                    isCurrent:
                        loadedMain != null && loadedMain == g.mainReciterId,
                    isPlaying: audio.isPlaying,
                    onTap: () => _open(context, g),
                  );
                },
              ),
            ),
          );
      }
    }
    slivers.add(
      SliverToBoxAdapter(
        child: SizedBox(height: 120 + MediaQuery.paddingOf(context).bottom),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // `.ptop::before` behind the screen bar (status bar + 56 + 18).
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: MediaQuery.paddingOf(context).top + 56 + 18,
            child: const ListeningTopFade(),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                ListeningScreenBar(title: ls.reciters),
                ListeningSearchBar(
                  key: const Key('reciters_search'),
                  controller: _query,
                  autofocus: widget.focusSearch,
                  hint: ls.reciterSearchHint,
                  semanticLabel: ls.reciterSearchLabel,
                  onChanged: (_) => setState(() {}),
                ),
                SizedBox(
                  height: 58,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    children: [
                      for (final f in ReciterFilter.values) ...[
                        _Chip(
                          key: Key('reciter_filter_${f.name}'),
                          label: switch (f) {
                            ReciterFilter.all => ls.chipAll,
                            ReciterFilter.popular => ls.mostPopular,
                            ReciterFilter.favourites => ls.favourites,
                          },
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                        if (f != ReciterFilter.values.last)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: ShaderMask(
                    shaderCallback:
                        (rect) => LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: const [Colors.transparent, Colors.white],
                          stops: [0, 18 / rect.height],
                        ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: CustomScrollView(slivers: slivers),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? c.accent : c.raise,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: selected ? c.onAccent : c.ink2,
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
