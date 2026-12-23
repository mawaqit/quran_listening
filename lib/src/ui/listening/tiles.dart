import 'package:flutter/rendering.dart' show OverflowBoxFit;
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
import '../design/glass.dart';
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
    // `.st-dl[aria-disabled="true"]{opacity:.35}` offline.
    final offline = context.select<ListeningController, bool>(
      (l) => l.connectivity.isOffline,
    );
    final chip = DownloadChip(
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
    return offline && state == SurahDownloadState.notDownloaded
        ? Opacity(opacity: 0.35, child: chip)
        : chip;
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
    this.checkIntro = false,
    this.reciterPage = false,
  });

  /// The reciter page's row (`.st2.rpx`): the download chip, then the glyph
  /// in a 78px column aligned to its end. Elsewhere (`.st2.nodel`) the glyph
  /// follows the text at its natural width.
  final bool reciterPage;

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

  /// Selection mode just started: the check circle pops in.
  final bool checkIntro;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final title = surahTitle(surah);
    final highlighted = selected ?? isCurrent;
    final ls = context.ls;
    final selecting = selected != null;
    final picked = selected ?? false;
    Widget glyph({double endPad = 0}) => ExcludeSemantics(
      child: Padding(
        padding: EdgeInsetsDirectional.only(end: endPad),
        child: Opacity(
          opacity: 0.9,
          child: SurahGlyph(surahId: surah.id, size: 34, color: c.accent),
        ),
      ),
    );
    final double endPadding = selecting ? 14 : (reciterPage ? 4 : 14);
    return Opacity(
      opacity: dimmed ? 0.45 : 1,
      child: Material(
        color: highlighted ? c.tint12 : c.raise,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
          side: BorderSide(
            color: highlighted ? c.tint22 : Colors.transparent,
            width: selecting ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: EdgeInsetsDirectional.only(start: 6, end: endPadding),
              child: Row(
                children: [
                  // In selection the play disc stays, faded (`.55`) until the
                  // row is ticked.
                  Opacity(
                    opacity: selecting && !picked ? 0.55 : 1,
                    child: IgnorePointer(
                      ignoring: selecting,
                      child: _PlayDisc(
                        key: Key('surah_play_${surah.id}'),
                        // Selection rows always show play (`selTileHTML`).
                        playing: !selecting && isCurrent && isPlaying,
                        label:
                            !selecting && isCurrent && isPlaying
                                ? ls.pauseSurah(title)
                                : ls.playSurah(title),
                        onPressed: onPlayPause ?? onTap,
                      ),
                    ),
                  ),
                  // Row gap 4 + `.st-main` padding 4; selecting, gap 4 +
                  // `.t` padding 8.
                  SizedBox(width: selecting ? 12 : 8),
                  Expanded(
                    child: Semantics(
                      button: !selecting,
                      checked: selected,
                      selected: isCurrent,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          top: 6,
                          bottom: 6,
                          end: 4,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          isCurrent && !selecting
                                              ? c.accent
                                              : c.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!reciterPage) ...[
                              SizedBox(width: selecting ? 4 : 10),
                              glyph(endPad: selecting ? 10 : 0),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (reciterPage) ...[
                    if (download != null) ...[
                      const SizedBox(width: 4),
                      // `.st-dl{width:40px;margin-inline-end:-10px}`: the
                      // chip takes 30px of the row and overlaps the glyph
                      // column by 10.
                      SizedBox(
                        width: 30,
                        height: 40,
                        child: OverflowBox(
                          minWidth: 40,
                          maxWidth: 40,
                          minHeight: 40,
                          maxHeight: 40,
                          alignment: AlignmentDirectional.centerStart,
                          child: download,
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 78,
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: glyph(endPad: 10),
                      ),
                    ),
                  ],
                  if (selecting)
                    ListeningCheckCircle(checked: picked, intro: checkIntro),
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
      // A list action at the app's size (the old rows' heart was 17px; the
      // Material glyph leaves a margin, so 22 draws about 19px wide).
      size: 22,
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
            // Top bar: the same glass disc as the back button, with the
            // heart in the accent colour, filled once favourited.
            child:
                !disc
                    ? icon
                    : SizedBox.square(
                      dimension: ListeningTokens.headerIcon,
                      child: GlassSurface(
                        shape: BoxShape.circle,
                        child: _HeartIcon(
                          fav
                              ? ListeningIcons.favourite
                              : ListeningIcons.favouriteOutline,
                          color: c.accent,
                        ),
                      ),
                    ),
          ),
        ),
      ),
    );
  }
}

/// The heart of the favourite disc: 20px in the 40px disc, like the app's
/// icon buttons; the glyph sits high, so it moves down 1px.
class _HeartIcon extends StatelessWidget {
  const _HeartIcon(this.icon, {required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
    child: Transform.translate(
      offset: const Offset(0, 1),
      child: Icon(icon, size: 20, color: color),
    ),
  );
}

// ------------------------------------------------------------ reciter tiles

/// The recitation's own name. Every recitation of a reciter carries the
/// reciter's whole moshaf list, and its `id` is its moshaf's id, so the name
/// comes from the matching moshaf (the first one may be another recitation).
String _recitationName(Reciter r) {
  for (final m in r.mushaf) {
    if (m.id == r.id) return m.name;
  }
  final style = r.style ?? '';
  if (style.isNotEmpty) return style;
  return r.mushaf.isNotEmpty ? r.mushaf.first.name : '';
}

/// "Hafs · Murattal" style label of a recitation.
String recitationShortLabel(Reciter r) {
  final name = _recitationName(r);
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
String recitationLongLabel(Reciter r) => _recitationName(r);

/// Row of the Reciters index.
class ListeningReciterRow extends StatelessWidget {
  const ListeningReciterRow({
    super.key,
    required this.group,
    required this.onTap,
    this.isCurrent = false,
    this.isPlaying = false,
    this.showFavourite = true,
    this.subtitle,
  });

  final ReciterGroup group;
  final VoidCallback onTap;

  /// This reciter is loaded in the player (playing or paused).
  final bool isCurrent;

  /// The player is playing (the badge's bars move; paused they rest).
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
      color: isCurrent ? c.tint12 : c.raise,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ListeningTokens.radiusTile),
        side: BorderSide(color: isCurrent ? c.tint22 : Colors.transparent),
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
                // 1px border + 10px padding (`.rl-row`).
                constraints: const BoxConstraints(minHeight: 70),
                child: Padding(
                  // `.rl-main{padding:10px 0;padding-inline-start:10px}`.
                  padding: const EdgeInsetsDirectional.fromSTEB(11, 11, 0, 11),
                  child: Row(
                    children: [
                      _RingedPhoto(
                        mainReciterId: group.mainReciterId,
                        size: 48,
                        badge:
                            isCurrent
                                ? _EqDisc(
                                  playing: isPlaying,
                                  size: 22,
                                  barSize: 9,
                                  border: c.raise,
                                )
                                : null,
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
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.075,
                                color: isCurrent ? c.accent : c.ink,
                              ),
                            ),
                            if (sub != null && sub.isNotEmpty) ...[
                              const SizedBox(height: 3),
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
          const SizedBox(width: 7),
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
  const _EqDisc({
    required this.playing,
    required this.size,
    this.barSize,
    this.border,
  });
  final bool playing;
  final double size;
  final double? barSize;

  /// 2px outline that separates the disc from the photo.
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.accent,
        border: border == null ? null : Border.all(color: border!, width: 2),
      ),
      child: Center(
        child: ListeningEqualiser(
          playing: playing,
          color: c.onAccent,
          size: barSize ?? size * 0.5,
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
    this.small = false,
    this.size,
  });

  final ReciterGroup group;
  final VoidCallback onTap;

  /// The photo with its ring, as wide as the name under it. Without one:
  /// 60 in 68, or as [small] says.
  final double? size;

  /// The Reciters screen's Recent shelf (`.avs.small`): 64 wide, 52px photo.
  final bool small;
  final bool isCurrent;
  final bool isPlaying;
  final bool showFavouriteBadge;
  final VoidCallback? onRemove;
  final String? removeLabel;

  static const _nameStyle = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w500,
  );

  /// Height of the avatar (photo, gap and two lines of name) as laid out:
  /// measured with the real font and text size, so a shelf sized with it
  /// never cuts the name.
  static double extent(
    BuildContext context, {
    bool small = false,
    double? size,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'A\nA',
        style: DefaultTextStyle.of(context).style.merge(_nameStyle),
      ),
      maxLines: 2,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final height = painter.height;
    painter.dispose();
    return (size ?? (small ? 52.0 : 60.0)) + 8 + height.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final pic = size ?? (small ? 52.0 : 60.0);
    final width = size ?? (small ? 64.0 : 68.0);
    return SizedBox(
      width: width,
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
                    width: pic,
                    height: pic,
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
                      size: pic - 6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _AvatarName(
                    name: group.name,
                    width: width,
                    style: _nameStyle.copyWith(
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
              top: pic - (small ? 12 : 20),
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
              top: -8,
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
                          border: Border.all(color: c.bg, width: 2),
                        ),
                        child: Icon(
                          ListeningIcons.close,
                          size: 8,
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

/// A reciter's name under the photo, on up to two lines, never split inside
/// a word ("Abdulrahma / n"). A word wider than the avatar takes up to 5px
/// of the 14px gap on each side, like the prototype's text spilling over;
/// wider still, the name gets smaller until the word fits.
class _AvatarName extends StatelessWidget {
  const _AvatarName({
    required this.name,
    required this.width,
    required this.style,
  });

  final String name;
  final double width;
  final TextStyle style;

  static const _spill = 5.0;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final word in name.split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: base),
        maxLines: 1,
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    final room = width + 2 * _spill;
    // Rounding: a word exactly as wide as the room must still fit.
    final lineWidth = (widest.ceilToDouble() + 1).clamp(width, room);
    final shrink = widest + 1 > room ? room / (widest + 1) : 1.0;
    return OverflowBox(
      minWidth: lineWidth,
      maxWidth: lineWidth,
      fit: OverflowBoxFit.deferToChild,
      child: Text(
        name,
        maxLines: 2,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(
          fontSize: (base.fontSize ?? 12) * shrink,
          letterSpacing: (base.letterSpacing ?? 0) * shrink,
        ),
      ),
    );
  }
}
