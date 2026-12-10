import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/listening_controller.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../listening/surah_facts.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/download_controller.dart';
import '../../providers/favorite_reciter.dart';
import '../design/download_chip.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';
import '../design/reciter_photo.dart';
import '../design/surah_glyph.dart';
import 'common.dart';

/// Download state of one surah in one recitation, from [DownloadController].
SurahDownloadState surahDownloadState(
  DownloadController d,
  int reciterId,
  int surahId,
) {
  if (d.singleSavedRecitation(reciterId: reciterId, recitationId: surahId) !=
      null) {
    return SurahDownloadState.downloaded;
  }
  final busy =
      (d.inProgressSurahs['$reciterId']?.containsKey('$surahId') ?? false) ||
      d.isQueued(reciterId: '$reciterId', chapterId: '$surahId');
  return busy
      ? SurahDownloadState.downloading
      : SurahDownloadState.notDownloaded;
}

double surahDownloadProgress(
  DownloadController d,
  int reciterId,
  int surahId,
) => d.inProgressSurahs['$reciterId']?['$surahId'] ?? 0;

/// The arrow / progress ring before a surah's glyph. Only this widget
/// rebuilds on download progress.
class SurahDownloadControl extends StatelessWidget {
  const SurahDownloadControl({
    super.key,
    required this.reciter,
    required this.surah,
  });

  final Reciter reciter;
  final SurahModel surah;

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DownloadController>();
    final state = surahDownloadState(d, reciter.id, surah.id);
    final title = surahTitle(surah);
    final ls = context.ls;
    return DownloadChip(
      key: Key('surah_download_${surah.id}'),
      state: state,
      progress: surahDownloadProgress(d, reciter.id, surah.id),
      downloadLabel: ls.downloadSurah(title),
      cancelLabel: '${ls.cancelDownload} $title',
      onDownload: () {
        final listening = context.listening;
        if (listening.connectivity.isOffline) {
          showListeningToast(context, ls.needsConnection);
          return;
        }
        listening.download(context, reciter, surah);
        showListeningToast(context, ls.downloadStarted(surah.name ?? title));
      },
      onCancel: () {
        context.listening.cancelDownload(context, reciter, surah.id);
        showListeningToast(context, ls.downloadCancelled(surah.name ?? title));
      },
    );
  }
}

/// Surah row of the reciter page, sheets and Downloads.
class ListeningSurahTile extends StatelessWidget {
  const ListeningSurahTile({
    super.key,
    required this.surah,
    required this.subtitle,
    required this.onTap,
    this.isCurrent = false,
    this.isPlaying = false,
    this.dimmed = false,
    this.onPlayPause,
    this.onLongPress,
    this.download,
    this.selected,
  });

  final SurahModel surah;
  final String subtitle;
  final VoidCallback onTap;

  /// Loaded in the player (playing or paused).
  final bool isCurrent;
  final bool isPlaying;

  /// Offline and not downloaded.
  final bool dimmed;
  final VoidCallback? onPlayPause;
  final VoidCallback? onLongPress;

  /// Download control shown before the glyph.
  final Widget? download;

  /// Selection mode: null = off, otherwise whether this row is ticked.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final title = surahTitle(surah);
    final highlighted = selected ?? isCurrent;
    final ls = context.ls;
    final selecting = selected != null;
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: highlighted ? c.tint12 : c.raise,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          side: BorderSide(color: highlighted ? c.tint22 : Colors.transparent),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  if (!selecting)
                    _PlayDisc(
                      key: Key('surah_play_${surah.id}'),
                      playing: isCurrent && isPlaying,
                      label:
                          isCurrent && isPlaying
                              ? ls.pauseSurah(title)
                              : ls.playSurah(title),
                      onPressed: onPlayPause ?? onTap,
                    )
                  else
                    const SizedBox(width: 10),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      button: !selecting,
                      checked: selected,
                      selected: isCurrent,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: c.ink3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (download != null)
                    Transform.translate(
                      offset: Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? -10
                            : 10,
                        0,
                      ),
                      child: download!,
                    ),
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 78,
                      child: Opacity(
                        opacity: 0.9,
                        child: Center(
                          child: SurahGlyph(
                            surahId: surah.id,
                            size: 34,
                            color: c.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (selecting) ...[
                    _CheckCircle(checked: selected!),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayDisc extends StatelessWidget {
  const _PlayDisc({
    super.key,
    required this.playing,
    required this.label,
    required this.onPressed,
  });

  final bool playing;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onPressed,
        radius: 22,
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: playing ? c.accent : c.raise2,
              ),
              child: Icon(
                playing ? ListeningIcons.pause : ListeningIcons.play,
                size: 13,
                color: playing ? c.onAccent : c.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckCircle extends StatelessWidget {
  const _CheckCircle({required this.checked});
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return AnimatedContainer(
      duration: ListeningTokens.fast,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: checked ? c.accent : Colors.transparent,
        border: Border.all(color: checked ? c.accent : c.ink3, width: 1.5),
        boxShadow: [if (checked) BoxShadow(color: c.tint22, spreadRadius: 4)],
      ),
      child:
          checked
              ? Icon(ListeningIcons.check, size: 13, color: c.onAccent)
              : null,
    );
  }
}

// ---------------------------------------------------------------- favourites

/// Favourites are stored per recitation id; a reciter counts as favourite
/// when any of their recitations is.
bool isFavouriteGroup(FavoriteReciter f, ReciterGroup g) =>
    g.recitations.any((r) => f.favoriteReciterUuids.contains('${r.id}'));

Future<void> toggleFavourite(BuildContext context, ReciterGroup g) async {
  final f = context.read<FavoriteReciter>();
  final ls = context.ls;
  if (isFavouriteGroup(f, g)) {
    for (final r in g.recitations) {
      if (f.favoriteReciterUuids.contains('${r.id}')) {
        await f.removeReciterFromFavorite('${r.id}');
      }
    }
    if (context.mounted) {
      showListeningToast(context, ls.removedFromFavourites(g.name));
    }
  } else {
    await f.addReciterToFavorite('${g.primary.id}');
    if (context.mounted) {
      showListeningToast(context, ls.addedToFavourites(g.name));
    }
  }
}

/// 44 heart toggle.
class FavouriteButton extends StatelessWidget {
  const FavouriteButton({super.key, required this.group, this.disc = false});

  final ReciterGroup group;

  /// Draw a 34 glass circle behind the heart (reciter page top bar).
  final bool disc;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final fav = isFavouriteGroup(context.watch<FavoriteReciter>(), group);
    final icon = Icon(
      fav ? ListeningIcons.favourite : ListeningIcons.favouriteOutline,
      size: 19,
      color: fav ? c.accent : c.ink3,
    );
    return Semantics(
      button: true,
      toggled: fav,
      label: context.ls.favouriteLabel(group.name),
      excludeSemantics: true,
      child: InkResponse(
        key: Key('favourite_${group.mainReciterId ?? group.primary.id}'),
        radius: 22,
        onTap: () => toggleFavourite(context, group),
        child: SizedBox.square(
          dimension: 44,
          child: Center(
            child:
                disc
                    ? Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.raise.withValues(alpha: 0.86),
                      ),
                      child: icon,
                    )
                    : icon,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ reciter tiles

/// "Hafs · Murattal" style label of a recitation.
String recitationShortLabel(Reciter r) {
  final name = r.mushaf.isNotEmpty ? r.mushaf.first.name : (r.style ?? '');
  // API names look like "Rewayat Hafs A'n Assem - Murattal".
  final parts = name.split(RegExp(r'\s+-\s+'));
  final riwaya =
      parts.first
          .replaceFirst(
            RegExp(r'^(Rewayat|Riwayat)\s+', caseSensitive: false),
            '',
          )
          .split(RegExp(r"\s+A'n\s+|\s+an\s+", caseSensitive: false))
          .first
          .trim();
  final style = parts.length > 1 ? parts.sublist(1).join(' - ').trim() : '';
  if (riwaya.isEmpty) return style;
  return style.isEmpty ? riwaya : '$riwaya · $style';
}

/// Full recitation text from the data.
String recitationLongLabel(Reciter r) =>
    r.mushaf.isNotEmpty ? r.mushaf.first.name : (r.style ?? '');

/// Row of the Reciters index.
class ListeningReciterRow extends StatelessWidget {
  const ListeningReciterRow({
    super.key,
    required this.group,
    required this.onTap,
    this.isPlaying = false,
    this.showFavourite = true,
    this.subtitle,
  });

  final ReciterGroup group;
  final VoidCallback onTap;
  final bool isPlaying;
  final bool showFavourite;

  /// Defaults to the recitation, shown only for single-recitation reciters.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final sub =
        subtitle ??
        (group.hasSeveralRecitations
            ? null
            : recitationLongLabel(group.primary));
    return Material(
      color: isPlaying ? c.tint12 : c.raise,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
        side: BorderSide(color: isPlaying ? c.tint22 : Colors.transparent),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: Key(
                'reciter_row_${group.mainReciterId ?? group.primary.id}',
              ),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 68),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      _RingedPhoto(
                        mainReciterId: group.mainReciterId,
                        size: 48,
                        badge:
                            isPlaying ? _EqDisc(playing: true, size: 22) : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                            if (sub != null && sub.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: c.ink3),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (showFavourite) FavouriteButton(group: group),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _RingedPhoto extends StatelessWidget {
  const _RingedPhoto({
    required this.mainReciterId,
    required this.size,
    this.badge,
  });

  final int? mainReciterId;
  final double size;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: c.tint22, spreadRadius: 3.5),
                BoxShadow(color: c.raise, spreadRadius: 2),
              ],
            ),
            child: ReciterPhoto(mainReciterId: mainReciterId, size: size),
          ),
          if (badge != null)
            PositionedDirectional(end: -4, bottom: -4, child: badge!),
        ],
      ),
    );
  }
}

class _EqDisc extends StatelessWidget {
  const _EqDisc({required this.playing, required this.size});
  final bool playing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent),
      child: Center(
        child: ListeningEqualiser(
          playing: playing,
          color: c.onAccent,
          size: size * 0.5,
        ),
      ),
    );
  }
}

/// Round reciter photo with the name under it (home and index shelves).
class ListeningReciterAvatar extends StatelessWidget {
  const ListeningReciterAvatar({
    super.key,
    required this.group,
    required this.onTap,
    this.isCurrent = false,
    this.isPlaying = false,
    this.showFavouriteBadge = false,
    this.onRemove,
    this.removeLabel,
  });

  final ReciterGroup group;
  final VoidCallback onTap;
  final bool isCurrent;
  final bool isPlaying;
  final bool showFavouriteBadge;
  final VoidCallback? onRemove;
  final String? removeLabel;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return SizedBox(
      width: 68,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            selected: isCurrent,
            label: group.name,
            excludeSemantics: true,
            child: InkWell(
              key: Key(
                'reciter_avatar_${group.mainReciterId ?? group.primary.id}',
              ),
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Column(
                children: [
                  // 60px: 3px of raise around the photo, an inset
                  // hairline, and for the current reciter a 2px accent ring
                  // 2px outside (drawn, so the size never changes).
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.raise,
                      boxShadow:
                          isCurrent
                              ? [
                                BoxShadow(color: c.bg, spreadRadius: 2),
                                BoxShadow(color: c.accent, spreadRadius: 4),
                              ]
                              : null,
                    ),
                    foregroundDecoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: c.hair),
                    ),
                    child: ReciterPhoto(
                      mainReciterId: group.mainReciterId,
                      size: 54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    group.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      color: isCurrent ? c.accent : c.ink2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isCurrent)
            PositionedDirectional(
              end: 2,
              top: 40,
              child:
                  isPlaying
                      ? _EqDisc(playing: true, size: 24)
                      : Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.accent,
                        ),
                        child: Icon(
                          ListeningIcons.check,
                          size: 12,
                          color: c.onAccent,
                        ),
                      ),
            ),
          if (showFavouriteBadge)
            PositionedDirectional(
              start: 0,
              top: 0,
              child: ExcludeSemantics(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c.raise,
                  ),
                  child: Icon(
                    ListeningIcons.favourite,
                    size: 13,
                    color: c.accent,
                  ),
                ),
              ),
            ),
          if (onRemove != null)
            PositionedDirectional(
              end: -6,
              top: -6,
              child: Semantics(
                button: true,
                label: removeLabel,
                excludeSemantics: true,
                child: InkResponse(
                  key: Key(
                    'recent_remove_${group.mainReciterId ?? group.primary.id}',
                  ),
                  radius: 20,
                  onTap: onRemove,
                  child: SizedBox.square(
                    dimension: 34,
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.raise2,
                        ),
                        child: Icon(
                          ListeningIcons.close,
                          size: 11,
                          color: c.ink2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
