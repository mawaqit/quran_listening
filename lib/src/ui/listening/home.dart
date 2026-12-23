import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../../extensions/theme_extension.dart';
import '../../listening/downloads_index.dart';
import '../../listening/listening_controller.dart';
import '../../listening/listening_history.dart';
import '../../listening/listening_playback.dart' show ListeningTrack;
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
import 'listening_shell.dart' show ListeningPageRoute;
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
  /// Whether the list has scrolled under the top bar.
  bool _scrolled = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      final scrolled = n.metrics.pixels > 0;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    }
    return false;
  }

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
    ListeningPageRoute(
      builder: (_) => RecitersIndexScreen(focusSearch: search),
    ),
  );

  void _openDownloads() => Navigator.of(
    context,
  ).push(ListeningPageRoute(builder: (_) => const DownloadsScreen()));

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
    final miniShown = context.select<AudioPlayerProvider, bool>(
      (a) => a.playingChapter != null && a.playingRecitor != null,
    );
    final loading = reciters.isEmpty && recitersProvider.isLoading && !offline;
    final failed = reciters.isEmpty && recitersProvider.isError;

    final favourites = [
      for (final g in groups)
        if (g.recitations.any((r) => favIds.contains('${r.id}'))) g,
    ];

    final children = <Widget>[];
    if (offline) {
      children.add(_OfflineStrip(hasDownloads: !downloads.isEmpty));
    }
    if (loading) {
      children.add(const _HomeSkeleton());
    } else {
      final continueCard = _ContinueCard.forHome(context, reciters, surahs);
      if (continueCard != null) children.add(continueCard);

      if (failed) {
        children
          ..add(ListeningSectionHeader(title: ls.reciters))
          ..add(const _RecitersError());
      } else {
        // The same offline as online: the reciters are saved on the device.
        // The design has no Recently played shelf: favourites only. With
        // none yet the shelf stays, holding an Add avatar that opens the
        // reciters list, where the hearts are.
        children
          ..add(ListeningSectionHeader(title: ls.yourFavourites))
          ..add(_ReciterShelf(groups: favourites, onAdd: _openIndex));
        final suggested = controller.suggested(
          reciters,
          exceptMainReciterIds: {
            for (final g in favourites)
              if (g.mainReciterId != null) g.mainReciterId!,
          },
          // More than any row shows: it takes what fits.
          limit: 20,
        );
        if (suggested.isNotEmpty) {
          children
            ..add(
              ListeningSectionHeader(
                title: ls.suggestedReciters,
                onSeeAll: _openIndex,
              ),
            )
            ..add(_SuggestedRow(groups: suggested));
        }
      }

      if (!failed && downloads.isEmpty) {
        children
          ..add(ListeningSectionHeader(title: ls.downloadedSurahs))
          ..add(_DownloadsEmptyCard(onBrowse: _openIndex));
      } else if (!failed && !downloads.isEmpty) {
        children
          ..add(
            ListeningSectionHeader(
              title: ls.downloadedSurahs,
              // Always: Downloads is also where downloads are deleted.
              onSeeAll: _openDownloads,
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
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ListView(
              key: const Key('listening_home_list'),
              // Foot spacer: 86px over the navbar, 168px while the mini
              // player shows.
              padding: EdgeInsets.only(
                top: top,
                bottom: widget.bottomInset + (miniShown ? 90 : 8),
              ),
              children: children,
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: GlassTopBar(
            scrolledUnder: _scrolled,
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
  const _OfflineStrip({required this.hasDownloads});

  /// Without downloads it doesn't say that they still play.
  final bool hasDownloads;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final ls = context.ls;
    return Container(
      key: const Key('listening_offline_strip'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.tint7,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(ListeningIcons.offline, size: 20, color: c.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: ls.offlineTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (hasDownloads) TextSpan(text: ' ${ls.offlineSub}'),
                ],
              ),
              style: TextStyle(fontSize: 14, height: 1.4, color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// What the Continue card shows.
class _ContinueItem {
  _ContinueItem(
    this.reciter,
    this.surah,
    this.position, {
    required this.live,
    this.starter = false,
  });
  final Reciter reciter;
  final SurahModel surah;
  final Duration position;
  final bool live;

  /// Nothing played yet: Al-Fatihah by the first suggested reciter, under
  /// "Start listening".
  final bool starter;
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.item});
  final _ContinueItem item;

  /// The card for the live session, or the last surah played; null when
  /// there is nothing to continue.
  static Widget? forHome(
    BuildContext context,
    List<Reciter> reciters,
    List<SurahModel> surahs,
  ) {
    if (listeningNowPlaying(context) case (final r?, final s?)) {
      return _ContinueCard(
        item: _ContinueItem(r, s, Duration.zero, live: true),
      );
    }
    final history = context.listening.history;
    if (surahs.isEmpty) return null;
    if (history == null || history.entries.isEmpty) {
      return _starter(context, reciters, surahs);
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
    // Offline too, greyed out if it can't play: a downloaded one instead
    // would not be the last surah played.
    final pick =
        items.where((p) => !p.$1.isFinished).firstOrNull ?? items.first;
    return _ContinueCard(item: pick.$2);
  }

  /// First visit: Al-Fatihah by the top suggested reciter, online only.
  static Widget? _starter(
    BuildContext context,
    List<Reciter> reciters,
    List<SurahModel> surahs,
  ) {
    final controller = context.listening;
    if (controller.connectivity.isOffline) return null;
    final group = controller.suggested(reciters, limit: 1).firstOrNull;
    final fatihah = surahById(surahs, 1);
    if (group == null || fatihah == null) return null;
    return _ContinueCard(
      item: _ContinueItem(
        group.primary,
        fatihah,
        Duration.zero,
        live: false,
        starter: true,
      ),
    );
  }

  Future<void> _onTap(BuildContext context, bool playable) async {
    final ls = context.ls;
    if (!playable) {
      showListeningToast(context, ls.needsConnection);
      return;
    }
    final audio = context.read<AudioPlayerProvider>();
    if (item.live) {
      // Stuck waiting for the network: play the saved file instead.
      if (await audio.playSavedFileIfStuck()) return;
      if (audio.isPlaying) {
        if (context.mounted) await showFullPlayer(context);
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
    final label =
        playing
            ? ls.nowPlaying
            : item.starter
            ? ls.startListening
            : ls.continueListening;
    final name = (item.surah.name ?? '').trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Opacity(
        opacity: playable ? 1 : 0.55,
        child: Semantics(
          button: true,
          enabled: playable,
          label:
              '$label: $name, ${item.reciter.reciterName}. ${playing
                  ? ls.openPlayer
                  : item.starter
                  ? ls.play
                  : ls.resume}',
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
                      // `.folio.cl .play-l .eq{height:14px}`, 3.5px bars 3 apart.
                      child: ListeningEqualiser(
                        playing: true,
                        color: c.folioOnAccent,
                        size: 14,
                        barWidth: 3.5,
                        gap: 3,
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
class _FolioCard extends StatefulWidget {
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
  State<_FolioCard> createState() => _FolioCardState();
}

class _FolioCardState extends State<_FolioCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final eyebrow = widget.eyebrow;
    final title = widget.title;
    final surahId = widget.surahId;
    final reciter = widget.reciter;
    final sub = widget.sub;
    final trailing = widget.trailing;
    final c = ListeningColors.of(context);
    final arabic = context.isArabicLanguage;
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
          // `.folio.cl:active .play-l{transform:scale(.94)}`
          onHighlightChanged: (v) => setState(() => _pressed = v),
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
                    // In Arabic the calligraphy alone: the name beside it
                    // would say the same twice.
                    if (!arabic) ...[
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
                    ],
                    // Beside the name it takes 24px of the row, so the card
                    // keeps its height.
                    Align(
                      widthFactor: 1,
                      heightFactor: arabic ? 1 : 24 / 40,
                      child: SurahGlyph(
                        surahId: surahId,
                        size: 40,
                        color: c.folioInk,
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
                      AnimatedScale(
                        scale: _pressed ? 0.94 : 1,
                        duration: const Duration(milliseconds: 140),
                        child:
                            trailing ??
                            _FolioDisc(
                              child: Icon(
                                ListeningIcons.play,
                                size: 16,
                                color: c.folioOnAccent,
                              ),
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
            // CSS blur 14.
            blurRadius: 11.26,
            spreadRadius: -8,
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

/// Between the home's favourite avatars, and between its suggested cards.
const _kReciterGap = 8.0;

/// Those avatars and cards have one size: as many as fit in [width] (without
/// the side margins) at 64px or more, enlarged to fill it.
({int count, double size}) _reciterRow(double width) {
  final count = math.max(1, (width + _kReciterGap) ~/ (64 + _kReciterGap));
  return (count: count, size: (width - (count - 1) * _kReciterGap) / count);
}

/// Horizontal row of reciter avatars.
class _ReciterShelf extends StatelessWidget {
  const _ReciterShelf({required this.groups, this.onAdd});

  final List<ReciterGroup> groups;

  /// When set and [groups] is empty, the shelf shows one Add avatar.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = _reciterRow(box.maxWidth - 2 * 16).size;
        // The avatar + 2px above and below.
        return SizedBox(
          height: 4 + ListeningReciterAvatar.extent(context, size: size),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            itemCount: groups.isEmpty && onAdd != null ? 1 : groups.length,
            separatorBuilder: (_, __) => const SizedBox(width: _kReciterGap),
            itemBuilder: (context, i) {
              if (groups.isEmpty) {
                return _AddFavouriteAvatar(size: size, onTap: onAdd!);
              }
              // The prototype's home avatars (`rav`) are a photo and a name:
              // no playing highlight and no favourite badge.
              final g = groups[i];
              return ListeningReciterAvatar(
                group: g,
                size: size,
                onTap: () => openReciter(context, g),
              );
            },
          ),
        );
      },
    );
  }
}

/// The empty Your favourites shelf: a dashed + circle the size of a reciter
/// avatar, named "Add", that opens the reciters list.
class _AddFavouriteAvatar extends StatelessWidget {
  const _AddFavouriteAvatar({required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final c = ListeningColors.of(context);
    return SizedBox(
      width: size,
      child: Semantics(
        button: true,
        label: '${ls.addFavourite}, ${ls.yourFavourites}',
        excludeSemantics: true,
        child: InkWell(
          key: const Key('favourites_add'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            children: [
              SizedBox.square(
                dimension: size,
                child: CustomPaint(
                  painter: _DashedCirclePainter(color: c.accent),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.accent.withValues(alpha: 0.08),
                    ),
                    child: Icon(ListeningIcons.plus, size: 25, color: c.accent),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                ls.addFavourite,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                  color: c.ink2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    final r = size.shortestSide / 2 - 0.75;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    const dashes = 22;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => old.color != color;
}

/// The empty Downloaded surahs section: one quiet line and a Browse
/// reciters link, centred, with no card around them.
class _DownloadsEmptyCard extends StatelessWidget {
  const _DownloadsEmptyCard({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    final ls = context.ls;
    final c = ListeningColors.of(context);
    final side = MediaQuery.sizeOf(context).width < 360 ? 24.0 : 56.0;
    return Padding(
      key: const Key('home_downloads_empty'),
      // Room under the header and wide side margins (less on narrow phones),
      // so the line wraps to two balanced, centred lines instead of running
      // edge to edge.
      padding: EdgeInsets.fromLTRB(side, 12, side, 0),
      child: Column(
        children: [
          _BalancedText(
            ls.homeDownloadsEmpty,
            style: TextStyle(fontSize: 13, height: 1.4, color: c.ink2),
          ),
          const SizedBox(height: 2),
          // A quiet text link, not a filled button, with a 40px target.
          Semantics(
            button: true,
            child: InkWell(
              key: const Key('home_downloads_browse'),
              borderRadius: BorderRadius.circular(8),
              onTap: onBrowse,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        ls.browseReciters,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(ListeningIcons.forward, size: 14, color: c.accent),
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

/// Centred text whose lines come out about the same length (CSS
/// `text-wrap: balance`): it takes the narrowest width that keeps the line
/// count it would have at full width, so no word is left alone on the last
/// line.
class _BalancedText extends StatelessWidget {
  const _BalancedText(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: DefaultTextStyle.of(context).style.merge(style),
          ),
          textAlign: TextAlign.center,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        int lines(double w) {
          painter.layout(maxWidth: w);
          return painter.computeLineMetrics().length;
        }

        var hi = box.maxWidth;
        final target = lines(hi);
        if (target > 1) {
          var lo = hi / 2;
          while (hi - lo > 1) {
            final mid = (lo + hi) / 2;
            if (lines(mid) <= target) {
              hi = mid;
            } else {
              lo = mid;
            }
          }
        }
        painter.dispose();
        return SizedBox(
          width: hi.ceilToDouble(),
          child: Text(text, textAlign: TextAlign.center, style: style),
        );
      },
    );
  }
}

/// One row of suggested reciters, as many as fit: See all has the rest.
class _SuggestedRow extends StatelessWidget {
  const _SuggestedRow({required this.groups});
  final List<ReciterGroup> groups;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, box) {
          final (:count, :size) = _reciterRow(box.maxWidth);
          final shown = groups.take(count).toList();
          // Every card's name at one size: the largest that fits each word
          // on a line, so a long word ("Abdulrahman") isn't cut in two.
          final fontSize = _suggestedNameSize(context, [
            for (final g in shown) g.name,
          ], size - 2 * _kSuggestedNameInset);
          return Row(
            children: [
              for (final (i, g) in shown.indexed) ...[
                if (i > 0) const SizedBox(width: _kReciterGap),
                SizedBox.square(
                  dimension: size,
                  child: _SuggestedCard(group: g, nameSize: fontSize),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

const _kSuggestedNameInset = 5.0;

TextStyle _suggestedNameStyle(double fontSize) => TextStyle(
  fontSize: fontSize,
  height: 1.2,
  letterSpacing: 0,
  fontWeight: FontWeight.w700,
  color: Colors.white,
  shadows: const [
    Shadow(
      color: Color(0x59000000),
      offset: Offset(0, 1),
      // CSS blur 2.
      blurRadius: 0.87,
    ),
  ],
);

/// A suggested reciter's name as shown: a line may break between words but
/// not after the hyphen of "Al-Shuraim" (a word joiner holds it).
String _suggestedNameText(String name) => name.replaceAll('-', '-\u2060');

/// 12px, or less (down to 9px) when a word of one of [names] is wider than
/// [width] at 12px.
double _suggestedNameSize(
  BuildContext context,
  List<String> names,
  double width,
) {
  if (width <= 0) return 12;
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  );
  var widest = 0.0;
  for (final name in names) {
    for (final word in _suggestedNameText(name).split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      painter
        ..text = TextSpan(
          text: word,
          style: DefaultTextStyle.of(
            context,
          ).style.merge(_suggestedNameStyle(12)),
        )
        ..layout();
      if (painter.width > widest) widest = painter.width;
    }
  }
  painter.dispose();
  if (widest <= width) return 12;
  // Text width grows with the font size; floor to half pixels.
  final size = (12 * width / widest * 2).floorToDouble() / 2;
  return size.clamp(9, 12).toDouble();
}

class _SuggestedCard extends StatelessWidget {
  const _SuggestedCard({required this.group, this.nameSize = 12});
  final ReciterGroup group;
  final double nameSize;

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
                          left: _kSuggestedNameInset,
                          right: _kSuggestedNameInset,
                          bottom: _kSuggestedNameInset,
                          child: Text(
                            _suggestedNameText(group.name),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _suggestedNameStyle(nameSize),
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
    // Playing a card plays on through all the downloads, like Downloads.
    final queue = downloadedTracks(downloads, reciters, surahs);
    final items = [for (final t in queue.take(4)) (t.reciter, t.surah)];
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
                    current: current,
                    queue: queue,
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
    required this.current,
    required this.queue,
  });

  final Reciter reciter;
  final SurahModel surah;
  final bool current;
  final List<ListeningTrack> queue;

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
          onTap: () => playOrOpen(context, reciter, surah, queue: queue),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                // The same box for every surah, so the names beside it line
                // up. At 24px the widest calligraphy (Al-Kafirun) is 44px:
                // all fit with 6px or more on each side. Larger system text
                // shrinks to the box. It stays while playing: no equaliser.
                Container(
                  key: Key('downloaded_glyph_${surah.id}'),
                  width: 56,
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: c.raise2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SurahGlyph(
                      surahId: surah.id,
                      size: 24,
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
                      const SizedBox(height: 1),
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
    // `.errcard`: a row with a dashed 1.5px `tint-3` edge, text, then Retry.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomPaint(
        key: const Key('listening_reciters_error'),
        painter: _DashedBorder(color: c.tint22, radius: 16, width: 1.5),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${ls.recitersError}\n',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      TextSpan(text: ls.recitersErrorSub),
                    ],
                  ),
                  style: TextStyle(fontSize: 14, height: 1.4, color: c.ink3),
                ),
              ),
              const SizedBox(width: 12),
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
        ),
      ),
    );
  }
}

/// CSS `border: dashed` around a rounded rectangle.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({
    required this.color,
    required this.radius,
    required this.width,
  });

  final Color color;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width;
    final rect = (Offset.zero & size).deflate(width / 2);
    final path =
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final dash = width * 3;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash * 2) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius || old.width != width;
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    // Prototype `skeleton()`.
    Widget tile() => Container(
      height: 112,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.raise,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListeningSkeleton(width: 28, height: 24, radius: 8),
          Center(child: ListeningSkeleton(width: 64, height: 26)),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.7,
                child: ListeningSkeleton(height: 14),
              ),
              SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: 0.5,
                child: ListeningSkeleton(height: 10, radius: 6),
              ),
            ],
          ),
        ],
      ),
    );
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
                              SizedBox(height: 10),
                              FractionallySizedBox(
                                widthFactor: 0.8,
                                child: ListeningSkeleton(height: 12),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 14),
                        ListeningSkeleton(width: 56, height: 56, circle: true),
                      ],
                    ),
                    SizedBox(height: 16),
                    ListeningSkeleton(height: 4, radius: 2),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const ListeningSkeleton(width: 110, height: 18),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    // `[1,2,3,4]` 72px items, 16 apart, 10 between circle
                    // and label.
                    for (var i = 0; i < 4; i++)
                      const Padding(
                        padding: EdgeInsetsDirectional.only(end: 16),
                        child: SizedBox(
                          width: 72,
                          child: Column(
                            children: [
                              ListeningSkeleton(
                                width: 72,
                                height: 72,
                                circle: true,
                              ),
                              SizedBox(height: 10),
                              ListeningSkeleton(
                                width: 60,
                                height: 10,
                                radius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const ListeningSkeleton(width: 90, height: 18),
              const SizedBox(height: 8),
              const ListeningSkeleton(width: 160, height: 12),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: tile()),
                  const SizedBox(width: 10),
                  Expanded(child: tile()),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: tile()),
                  const SizedBox(width: 10),
                  Expanded(child: tile()),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
