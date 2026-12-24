import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../generated/assets.dart';
import '../../core/api/quran_api.dart';
import '../../listening/reciter_artwork.dart';
import 'listening_tokens.dart';

/// Round reciter photo from the CDN, on a plain disc while it loads. The
/// default avatar is for reciters without a photo, on error, or when
/// [mainReciterId] is null: before a photo it would flash. [ring] adds the
/// accent ring.
class ReciterPhoto extends StatelessWidget {
  const ReciterPhoto({
    super.key,
    required this.mainReciterId,
    this.size = ListeningTokens.reciterPhoto,
    this.ring = false,
    this.square = false,
    this.alignment = const Alignment(0, -0.56),
  });

  final int? mainReciterId;
  final double size;
  final bool ring;

  /// Photos up to this size share one picture in memory, so one already seen
  /// is there at once on the next screen. It fits all but the reciter page's
  /// and the player's large ones, which start from it.
  static const _sharedSize = 80.0;

  /// Unclipped square (the caller clips it), e.g. full-bleed cards.
  final bool square;

  /// Faces sit high in the photos: focus 50% / 22%.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    // The default avatar is a transparent drawing with room around the
    // figure: on a filled disc and enlarged, it reads as a photo of the
    // same size as the others (no small figure lost against the page).
    final c = ListeningColors.of(context);
    final disc = Color.alphaBlend(c.tint22, c.raise2);
    final fallback = ColoredBox(
      color: disc,
      // The drawing spans 10%–89% of the image height. Enlarged 1.12× about
      // a point just above the top, the shoulders meet the bottom edge and
      // the cap keeps ~12% headroom (anchoring the bottom cut the cap off).
      child: Transform.scale(
        scale: 1.12,
        alignment: const Alignment(0, -1.11),
        child: Image.asset(
          Assets.recitersDefaultAvatar,
          package: 'mawaqit_quran_listening',
          fit: BoxFit.cover,
        ),
      ),
    );
    final id = mainReciterId;
    final large = size > _sharedSize;
    // The width alone: not every photo is square.
    final cacheWidth =
        (math.max(size, _sharedSize) * MediaQuery.devicePixelRatioOf(context))
            .round();
    final noPhoto = id != null && ReciterArtwork.hasNoPhoto(id);
    final Widget? loading =
        noPhoto
            ? fallback
            : large
            ? ReciterPhoto(
              mainReciterId: id,
              size: _sharedSize,
              square: true,
              alignment: alignment,
            )
            : null;
    final image = SizedBox.square(
      dimension: ring ? size - 6 : size,
      child: ClipRect(
        child:
            id == null
                ? fallback
                : ColoredBox(
                  color: disc,
                  child: CachedNetworkImage(
                    imageUrl: reciterPictureUrl(id),
                    cacheManager: ReciterArtwork.photos,
                    memCacheWidth: cacheWidth,
                    fit: BoxFit.cover,
                    alignment: alignment,
                    // A short fade from the disc; over a picture, none.
                    fadeInDuration:
                        loading == null
                            ? const Duration(milliseconds: 150)
                            : Duration.zero,
                    fadeOutDuration: Duration.zero,
                    placeholder: (_, __) => loading ?? const SizedBox.expand(),
                    imageBuilder:
                        noPhoto
                            ? (_, photo) {
                              ReciterArtwork.photoLoaded(id);
                              return Image(
                                image: photo,
                                fit: BoxFit.cover,
                                alignment: alignment,
                              );
                            }
                            : null,
                    errorWidget: (_, __, ___) => fallback,
                    errorListener: (e) => ReciterArtwork.photoFailed(id, e),
                  ),
                ),
      ),
    );
    if (square) return ExcludeSemantics(child: image);
    final photo = ClipOval(child: image);
    if (!ring) return ExcludeSemantics(child: photo);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: ListeningColors.of(context).tint22,
            width: 1.5,
          ),
        ),
        child: photo,
      ),
    );
  }
}

/// Overlapping reciter photos with a "+n" bubble for the rest, as on the
/// "Can't find a surah?" card.
class ReciterAvatarStack extends StatelessWidget {
  const ReciterAvatarStack({
    super.key,
    required this.mainReciterIds,
    required this.total,
    this.maxShown = 3,
    this.size = 28,
  });

  final List<int> mainReciterIds;

  /// How many reciters there are in all; the bubble shows total minus shown.
  final int total;
  final int maxShown;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = mainReciterIds.take(maxShown).toList();
    final rest = total - shown.length;
    final step = size * 0.7;
    final count = shown.length + (rest > 0 ? 1 : 0);
    if (count == 0) return const SizedBox.shrink();
    final colors = ListeningColors.of(context);
    // `.stack img{box-shadow:0 0 0 2px var(--raise)}`: a ring outside the
    // 28px photo.
    BoxDecoration ring() => BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: colors.raise, spreadRadius: 2)],
    );
    return SizedBox(
      width: size + step * (count - 1),
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: step * i,
              child: DecoratedBox(
                decoration: ring(),
                child: ReciterPhoto(mainReciterId: shown[i], size: size),
              ),
            ),
          if (rest > 0)
            PositionedDirectional(
              start: step * shown.length,
              child: Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: ring().copyWith(color: colors.raise2),
                foregroundDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.tint22),
                ),
                child: Text(
                  '+$rest',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: colors.ink2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
