import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../listening/downloads_index.dart';
import '../../listening/listening_controller.dart';
import '../../listening/listening_history.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/audio_provider.dart';
import '../../providers/download_controller.dart';
import '../../providers/favorite_reciter.dart';
import '../../providers/recitation_controller.dart';
import '../../providers/reciters_controller.dart';
import '../design/glass.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import '../design/reciter_photo.dart';
import '../design/surah_glyph.dart';
import 'actions.dart';
import 'common.dart';
import 'downloads_screen.dart';
import 'player.dart';
import 'reciters_index.dart';
import 'tiles.dart';

/// The Listening home: Continue listening, reciters, suggestions and
/// downloaded surahs.
class ListeningHome extends StatefulWidget {
  const ListeningHome({super.key, this.modeSwitch, this.bottomInset = 0});

  /// The host's Reading / Listening switch, shown in the middle of the top
  /// bar. Without it the bar shows the "Listening" title.
  final Widget? modeSwitch;

  /// Room to leave under the content (mini player, navbar).
  final double bottomInset;

  @override
  State<ListeningHome> createState() => _ListeningHomeState();
}

class _ListeningHomeState extends State<ListeningHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final controller = context.listening;
    controller.connectivity.refresh();
    final reciters = context.read<RecitorsProvider>();
    // After a failure the error card offers Retry instead.
    if (reciters.reciters.isEmpty && !reciters.isError) {
      reciters.getReciters(context);
    }
    context.read<DownloadController>().loadDownloadedRecitations();
    final recitations = context.read<RecitationsManager>();
    if (recitations.surahs.isEmpty) recitations.initializeSurahs();
  }

  void _openIndex({bool search = false}) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => RecitersIndexScreen(focusSearch: search)),
  );

  void _openDownloads() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const DownloadsScreen()));

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final controller = context.watch<ListeningController>();
    final offline = context.select<ListeningController, bool>(
      (c) => c.connectivity.isOffline,
    );
    final recitersProvider = context.watch<RecitorsProvider>();
    final reciters = recitersProvider.reciters;
    final groups = controller.groups(reciters);
    final surahs = listeningSurahs(context, listen: true);
    context.watch<DownloadController>();
    final downloads = controller.downloads;
    final favIds = context.watch<FavoriteReciter>().favoriteReciterUuids;
    final loading = reciters.isEmpty && recitersProvider.isLoading && !offline;
    final failed = reciters.isEmpty && recitersProvider.isError;

    final favourites = [
      for (final g in groups)
        if (g.recitations.any((r) => favIds.contains('${r.id}'))) g,
    ];
    final recent = [
      for (final id in controller.recentMainReciterIds())
        if (groupByMainId(groups, id) case final g?) g,
    ];

    final children = <Widget>[];
    if (offline) children.add(const _OfflineStrip());
    if (loading) {
      children.add(const _HomeSkeleton());
    } else {
      final continueCard = _ContinueCard.forHome(context, reciters, surahs);
      if (continueCard != null) children.add(continueCard);

      if (failed) {
        children
          ..add(ListeningSectionHeader(title: ls.reciters))
          ..add(const _RecitersError());
      } else if (offline) {
        final offlineGroups = [
          for (final g in groups)
            if (g.recitations.any((r) => downloads.countFor(r.id) > 0)) g,
        ];
        if (offlineGroups.isNotEmpty) {
          children
            ..add(ListeningSectionHeader(title: ls.availableOffline))
            ..add(_ReciterShelf(groups: offlineGroups));
        }
      } else {
        final shelf = favourites.isNotEmpty ? favourites : recent;
        if (shelf.isNotEmpty) {
          children
            ..add(
              ListeningSectionHeader(
                title:
                    favourites.isNotEmpty
                        ? ls.yourFavourites
                        : ls.recentlyPlayed,
              ),
            )
            ..add(
              _ReciterShelf(
                groups: shelf,
                showFavouriteBadge: favourites.isEmpty,
                favIds: favIds,
              ),
            );
        }
        final suggested = controller.suggested(
          reciters,
          exceptMainReciterIds: {
            for (final g in [...favourites, ...recent])
              if (g.mainReciterId != null) g.mainReciterId!,
          },
          limit: 4,
        );
        if (suggested.isNotEmpty) {
          children
            ..add(
              ListeningSectionHeader(
                title: ls.suggestedReciters,
                onSeeAll: _openIndex,
              ),
            )
            ..add(_SuggestedGrid(groups: suggested));
        }
      }

      if (!failed && !downloads.isEmpty) {
        children
          ..add(
            ListeningSectionHeader(
              title: ls.downloadedSurahs,
              onSeeAll: downloads.count > 4 ? _openDownloads : null,
            ),
          )
          ..add(
            _DownloadedGrid(
              downloads: downloads,
              reciters: reciters,
              surahs: surahs,
            ),
          );
      }
    }

    final top = GlassTopBar.heightOf(context);
    return Stack(
      children: [
        RefreshIndicator(
          edgeOffset: top,
          onRefresh: () async {
            await context.listening.connectivity.refresh();
            if (context.mounted) {
              await context.read<RecitorsProvider>().getReciters(context);
            }
          },
          child: ListView(
            key: const Key('listening_home_list'),
            padding: EdgeInsets.only(top: top, bottom: widget.bottomInset + 24),
            children: children,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: GlassTopBar(
            title:
                widget.modeSwitch ??
                Semantics(
                  header: true,
                  child: Text(
                    ls.listening,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            trailing: [
              GlassIconButton(
                key: const Key('listening_home_search'),
                icon: ListeningIcons.search,
                semanticLabel: ls.searchReciters,
                onPressed: () => _openIndex(search: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OfflineStrip extends StatelessWidget {
  const _OfflineStrip();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    return Container(
      key: const Key('listening_offline_strip'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.tint7,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(ListeningIcons.offline, size: 18, color: c.bad),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: ls.offlineTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: ' ${ls.offlineSub}'),
                ],
              ),
              style: TextStyle(fontSize: 13, color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the Continue card shows.
class _ContinueItem {
  _ContinueItem(this.reciter, this.surah, this.position, {required this.live});
  final Reciter reciter;
  final SurahModel surah;
  final Duration position;
  final bool live;
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.item});
  final _ContinueItem item;

  /// The card for the live session, or the best history item; null when
  /// there is nothing to continue.
  static Widget? forHome(
    BuildContext context,
    List<Reciter> reciters,
    List<SurahModel> surahs,
  ) {
    final audio = context.watch<AudioPlayerProvider>();
    if (audio.playingRecitor != null && audio.playingChapter != null) {
      return _ContinueCard(
        item: _ContinueItem(
          audio.playingRecitor!,
          surahById(surahs, audio.playingChapter!.id) ?? audio.playingChapter!,
          Duration.zero,
          live: true,
        ),
      );
    }
    final history = context.listening.history;
    if (history == null || history.entries.isEmpty || surahs.isEmpty) {
      return null;
    }
    Reciter? reciterOf(ListeningHistoryEntry e) {
      for (final r in reciters) {
        if (r.id == e.reciterId) return r;
      }
      return null;
    }

    _ContinueItem? itemOf(ListeningHistoryEntry e) {
      final r = reciterOf(e);
      final s = surahById(surahs, e.surahId);
      if (r == null || s == null) return null;
      return _ContinueItem(r, s, e.position, live: false);
    }

    final items = [
      for (final e in history.entries)
        if (itemOf(e) case final i?) (e, i),
    ];
    if (items.isEmpty) return null;
    final pick =
        items
            .where(
              (p) =>
                  !p.$1.isFinished &&
                  canPlay(context, p.$2.reciter, p.$2.surah.id),
            )
            .firstOrNull ??
        items.where((p) => !p.$1.isFinished).firstOrNull ??
        items.first;
    return _ContinueCard(item: pick.$2);
  }

  Future<void> _onTap(BuildContext context, bool playable) async {
    final ls = context.ls;
    if (!playable) {
      showListeningToast(context, ls.needsConnection);
      return;
    }
    final audio = context.read<AudioPlayerProvider>();
    if (item.live) {
      if (audio.isPlaying) {
        await showFullPlayer(context);
        return;
      }
      if (audio.audioPlayer.processingState == ProcessingState.completed) {
        await audio.audioPlayer.seek(Duration.zero);
      }
      await audio.play();
      return;
    }
    await play(context, item.reciter, item.surah, startAt: item.position);
  }

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final c = ListeningColors.of(context);
    final audio = context.watch<AudioPlayerProvider>();
    final playing = item.live && audio.isPlaying;
    final playable = canPlay(context, item.reciter, item.surah.id);
    final label = playing ? ls.nowPlaying : ls.continueListening;
    final name = (item.surah.name ?? '').trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Opacity(
        opacity: playable ? 1 : 0.55,
        child: Semantics(
          button: true,
          enabled: playable,
          label:
              '$label: $name, ${item.reciter.reciterName}. ${playing ? ls.openPlayer : ls.resume}',
          excludeSemantics: true,
          child: _FolioCard(
            key: const Key('listening_continue_card'),
            onTap: () => _onTap(context, playable),
            eyebrow: label,
            title: name,
            surahId: item.surah.id,
            reciter: item.reciter,
            sub: recitationLongLabel(item.reciter),
            trailing:
                playing
                    ? _FolioDisc(
                      child: ListeningEqualiser(
                        playing: true,
                        color: c.folioOnAccent,
                        size: 14,
                      ),
                    )
                    : null,
          ),
        ),
      ),
    );
  }
}

/// The Continue listening card (prototype `.folio.cl`).
class _FolioCard extends StatelessWidget {
  const _FolioCard({
    super.key,
    required this.onTap,
    required this.eyebrow,
    required this.title,
    required this.surahId,
    required this.reciter,
    required this.sub,
    this.trailing,
  });

  final VoidCallback onTap;
  final String eyebrow;
  final String title;
  final int surahId;
  final Reciter? reciter;
  final String sub;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final radius = BorderRadius.circular(ListeningTokens.radiusCard);
    return Container(
      decoration: BoxDecoration(
        gradient: c.folio,
        borderRadius: radius,
        boxShadow: [c.folioShadow],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.13,
                    color: c.folioInk2,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: c.folioInk,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 14),
                      child: SizedBox(
                        width: 40,
                        child: Center(
                          child: SurahGlyph(
                            surahId: surahId,
                            size: 32,
                            color: c.folioInk,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.white.withValues(alpha: 0.22),
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: ReciterPhoto(
                          mainReciterId: reciter?.mainReciterId,
                          size: 40,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reciter?.reciterName ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.folioInk,
                              ),
                            ),
                            if (sub.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.folioInk2,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      trailing ??
                          _FolioDisc(
                            child: Icon(
                              ListeningIcons.play,
                              size: 16,
                              color: c.folioOnAccent,
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The 40px play disc on the Continue listening card.
class _FolioDisc extends StatelessWidget {
  const _FolioDisc({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.folioAccent,
        boxShadow: [
          BoxShadow(
            color: c.folioAccent,
            offset: const Offset(0, 6),
            blurRadius: 14,
            spreadRadius: -8,
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

/// Horizontal row of reciter avatars.
class _ReciterShelf extends StatelessWidget {
  const _ReciterShelf({
    required this.groups,
    this.showFavouriteBadge = false,
    this.favIds = const [],
  });

  final List<ReciterGroup> groups;
  final bool showFavouriteBadge;
  final List<String> favIds;

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final playingId = audio.playingRecitor?.mainReciterId;
    // Photo (60) + gap (8) + two lines of name, which grow with text size,
    // + 2px above and below.
    final nameHeight = MediaQuery.textScalerOf(context).scale(12) * 1.3 * 2;
    return SizedBox(
      height: 72 + nameHeight + 1,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
        itemCount: groups.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final g = groups[i];
          final current = playingId != null && playingId == g.mainReciterId;
          return ListeningReciterAvatar(
            group: g,
            isCurrent: current,
            isPlaying: current && audio.isPlaying,
            showFavouriteBadge:
                showFavouriteBadge &&
                g.recitations.any((r) => favIds.contains('${r.id}')),
            onTap: () => openReciter(context, g),
          );
        },
      ),
    );
  }
}

class _SuggestedGrid extends StatelessWidget {
  const _SuggestedGrid({required this.groups});
  final List<ReciterGroup> groups;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child:
                  i < groups.length
                      ? _SuggestedCard(group: groups[i])
                      : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }
}

class _SuggestedCard extends StatelessWidget {
  const _SuggestedCard({required this.group});
  final ReciterGroup group;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: group.name,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          child: Material(
            color: ListeningColors.of(context).raise2,
            child: InkWell(
              key: Key('suggested_${group.mainReciterId ?? group.primary.id}'),
              onTap: () => openReciter(context, group),
              child: LayoutBuilder(
                builder:
                    (context, box) => Stack(
                      fit: StackFit.expand,
                      children: [
                        ReciterPhoto(
                          mainReciterId: group.mainReciterId,
                          size: box.maxWidth,
                          square: true,
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0x00100622),
                                Color(0x00100622),
                                Color(0x8C100622),
                                Color(0xEB100622),
                              ],
                              stops: [0, 0.5, 0.68, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 8,
                          child: Text(
                            group.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: Color(0x59000000),
                                  offset: Offset(0, 1),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DownloadedGrid extends StatelessWidget {
  const _DownloadedGrid({
    required this.downloads,
    required this.reciters,
    required this.surahs,
  });

  final DownloadsIndex downloads;
  final List<Reciter> reciters;
  final List<SurahModel> surahs;

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioPlayerProvider>();
    final items = <(Reciter, SurahModel)>[];
    for (final d in downloads.surahs.reversed) {
      final r = reciters.where((r) => r.id == d.reciterId).firstOrNull;
      final s = surahById(surahs, d.surahId);
      if (r != null && s != null) items.add((r, s));
      if (items.length == 4) break;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (r, s) in items)
            LayoutBuilder(
              builder: (context, _) {
                final width = (MediaQuery.sizeOf(context).width - 32 - 8) / 2;
                final current = isCurrentTrack(audio, r, s.id);
                return SizedBox(
                  width: width,
                  child: _DownloadedCard(
                    reciter: r,
                    surah: s,
                    playing: current && audio.isPlaying,
                    current: current,
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DownloadedCard extends StatelessWidget {
  const _DownloadedCard({
    required this.reciter,
    required this.surah,
    required this.playing,
    required this.current,
  });

  final Reciter reciter;
  final SurahModel surah;
  final bool playing;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final name = (surah.name ?? '').trim();
    return Semantics(
      button: true,
      selected: current,
      label: '$name, ${reciter.reciterName}',
      excludeSemantics: true,
      child: Material(
        color: current ? c.tint7 : c.raise,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('downloaded_card_${reciter.id}_${surah.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => playOrOpen(context, reciter, surah),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.raise2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child:
                        current
                            ? ListeningEqualiser(
                              playing: playing,
                              color: c.accent,
                              size: 16,
                            )
                            : SurahGlyph(
                              surahId: surah.id,
                              size: 26,
                              color: c.accent,
                            ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: current ? c.accent : c.ink,
                        ),
                      ),
                      Text(
                        reciter.reciterName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.ink3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecitersError extends StatelessWidget {
  const _RecitersError();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    return Container(
      key: const Key('listening_reciters_error'),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.tint22),
      ),
      child: Column(
        children: [
          Text(
            ls.recitersError,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ls.recitersErrorSub,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: c.ink3),
          ),
          const SizedBox(height: 12),
          ListeningPillButton(
            key: const Key('listening_retry'),
            label: ls.retry,
            icon: ListeningIcons.refresh,
            onPressed: () async {
              await context.listening.connectivity.refresh();
              if (context.mounted) {
                await context.read<RecitorsProvider>().getReciters(context);
              }
            },
          ),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      label: context.ls.loading,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.raise,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListeningSkeleton(width: 120, height: 12),
                    SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FractionallySizedBox(
                                widthFactor: 0.6,
                                child: ListeningSkeleton(height: 18),
                              ),
                              SizedBox(height: 8),
                              FractionallySizedBox(
                                widthFactor: 0.8,
                                child: ListeningSkeleton(height: 12),
                              ),
                            ],
                          ),
                        ),
                        ListeningSkeleton(width: 56, height: 56, circle: true),
                      ],
                    ),
                    SizedBox(height: 14),
                    ListeningSkeleton(height: 4),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const ListeningSkeleton(width: 110, height: 18),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    const Padding(
                      padding: EdgeInsetsDirectional.only(end: 16),
                      child: Column(
                        children: [
                          ListeningSkeleton(
                            width: 60,
                            height: 60,
                            circle: true,
                          ),
                          SizedBox(height: 8),
                          ListeningSkeleton(width: 52, height: 10),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 24),
              const ListeningSkeleton(width: 90, height: 18),
              const SizedBox(height: 8),
              const ListeningSkeleton(width: 160, height: 12),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.5,
                children: List.generate(
                  4,
                  (_) => const ListeningSkeleton(height: 112, radius: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
