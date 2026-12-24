import 'package:flutter/material.dart' show Icons;
import 'package:flutter/widgets.dart';

/// Icons of the Listening redesign, taken from the host app's `MawaqitIcons`
/// font (same code points as the app's generated `mawaqit_icons_icons.dart`).
///
/// The font is declared by the app, so [fontPackage] stays null. Add a glyph
/// with the app's icon editor first, then mirror its code point here.
abstract final class ListeningIcons {
  static const _family = 'MawaqitIcons';

  static const IconData play = IconData(0xe85b, fontFamily: _family);
  static const IconData pause = IconData(0xe857, fontFamily: _family);
  static const IconData download = IconData(0xe82a, fontFamily: _family);
  static const IconData downloaded = IconData(0xe82c, fontFamily: _family);
  static const IconData close = IconData(0xe821, fontFamily: _family);
  static const IconData plus = IconData(0xe85c, fontFamily: _family);
  static const IconData check = IconData(0xe81b, fontFamily: _family);
  static const IconData search = IconData(0xe866, fontFamily: _family);
  static const IconData repeat = IconData(0xe862, fontFamily: _family);
  static const IconData previous = IconData(0xe863, fontFamily: _family);
  static const IconData next = IconData(0xe864, fontFamily: _family);
  static const IconData arrowDown = IconData(0xe80b, fontFamily: _family);
  static const IconData delete = IconData(0xe826, fontFamily: _family);
  static const IconData headphones = IconData(0xe837, fontFamily: _family);
  static const IconData quran = IconData(0xe85f, fontFamily: _family);
  static const IconData moreVert = IconData(0xe84b, fontFamily: _family);
  static const IconData back = IconData(
    0xe80c,
    fontFamily: _family,
    matchTextDirection: true,
  );
  static const IconData forward = IconData(
    0xe80d,
    fontFamily: _family,
    matchTextDirection: true,
  );

  // Not in the MawaqitIcons font yet. TODO: add a heart (outline and
  // filled) and a wifi-off glyph with tool/icons/icon_editor.html in the
  // app, then point these at their MawaqitIcons code points.
  static const IconData favourite = Icons.favorite_rounded;
  static const IconData favouriteOutline = Icons.favorite_border_rounded;
  static const IconData offline = Icons.wifi_off_rounded;
  static const IconData refresh = IconData(0xe861, fontFamily: _family);
  static const IconData info = IconData(0xe83e, fontFamily: _family);
}
