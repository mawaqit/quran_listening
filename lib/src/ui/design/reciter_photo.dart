import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../generated/assets.dart';
import '../../core/api/quran_api.dart';
import '../../extensions/theme_extension.dart';
import 'listening_tokens.dart';

/// Round reciter photo from the CDN, with the default avatar while loading,
/// on error, or when [mainReciterId] is null. [ring] adds the accent ring.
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

  /// Unclipped square (the caller clips it), e.g. full-bleed cards.
  final bool square;

  /// Faces sit high in the photos: focus 50% / 22%.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      Assets.recitersDefaultAvatar,
      package: 'mawaqit_quran_listening',
      fit: BoxFit.cover,
      alignment: alignment,
    );
    final cacheSize = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final image = SizedBox.square(
      dimension: ring ? size - 6 : size,
      child:
          mainReciterId == null
              ? fallback
              : CachedNetworkImage(
                imageUrl: reciterPictureUrl(mainReciterId!),
                memCacheWidth: cacheSize,
                memCacheHeight: cacheSize,
                fit: BoxFit.cover,
                alignment: alignment,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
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
    final surface = context.colorScheme.surface;
    Widget outlined(Widget child, {Color? border, double width = 2}) =>
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: border ?? surface, width: width),
          ),
          child: child,
        );
    final colors = ListeningColors.of(context);
    return SizedBox(
      width: size + step * (count - 1),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: step * i,
              child: outlined(
                ReciterPhoto(mainReciterId: shown[i], size: size - 4),
              ),
            ),
          if (rest > 0)
            PositionedDirectional(
              start: step * shown.length,
              child: outlined(
                Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.alphaBlend(colors.tint12, surface),
                  ),
                  child: Text(
                    '+$rest',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w700,
                      color: colors.accent,
                    ),
                  ),
                ),
                border: colors.tint22,
                width: 1,
              ),
            ),
        ],
      ),
    );
  }
}
