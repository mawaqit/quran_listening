import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter/semantics.dart';

import '../../listening/listening_strings.dart';
import '../design/glass.dart';
import '../design/listening_icons.dart';
import '../design/listening_tokens.dart';

/// Top bar of a pushed Listening screen: back, title, optional end action.
class ListeningScreenBar extends StatelessWidget {
  const ListeningScreenBar({
    super.key,
    required this.title,
    this.leading,
    this.trailing,
  });

  final String title;

  /// Replaces the back button (e.g. Cancel in selection mode).
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            leading ??
                GlassIconButton(
                  key: const Key('listening_screen_back'),
                  icon: ListeningIcons.back,
                  size: ListeningTokens.headerIcon,
                  // `#device .ib[data-act=pop] .mi{font-size:28px}`
                  iconSize: 28,
                  semanticLabel: context.ls.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
            const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
          ],
        ),
      ),
    );
  }
}

/// For a list whose search text changed: back up to [offset], where its first
/// result shows. Left where it was, the first results would be above the
/// screen.
void scrollToFirstResult(ScrollController scroll, {double offset = 0}) {
  if (scroll.hasClients && scroll.offset > offset) scroll.jumpTo(offset);
}

/// Search field of the Listening screens: 44 tall, clear button only while
/// there is text; clearing keeps the focus in the field.
class ListeningSearchBar extends StatefulWidget {
  const ListeningSearchBar({
    super.key,
    required this.controller,
    required this.hint,
    this.semanticLabel,
    this.onChanged,
    this.focusNode,
    this.autofocus = false,
    this.margin = const EdgeInsets.fromLTRB(16, 4, 16, 0),
  });

  final TextEditingController controller;
  final String hint;
  final String? semanticLabel;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final bool autofocus;
  final EdgeInsetsGeometry margin;

  @override
  State<ListeningSearchBar> createState() => _ListeningSearchBarState();
}

class _ListeningSearchBarState extends State<ListeningSearchBar> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    widget.controller.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focus.removeListener(_rebuild);
    widget.controller.removeListener(_rebuild);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final focused = _focus.hasFocus;
    final hasText = widget.controller.text.isNotEmpty;
    return Padding(
      padding: widget.margin,
      child: AnimatedContainer(
        duration: ListeningTokens.fast,
        height: 44,
        decoration: BoxDecoration(
          color: c.raise,
          borderRadius: BorderRadius.circular(ListeningTokens.radiusSearch),
          border: Border.all(color: focused ? c.accent : Colors.transparent),
          boxShadow: [if (focused) BoxShadow(color: c.tint12, spreadRadius: 3)],
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(ListeningIcons.search, size: 16, color: c.ink3),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                onChanged: widget.onChanged,
                textInputAction: TextInputAction.search,
                style: TextStyle(fontSize: 15, color: c.ink),
                cursorColor: c.accent,
                textAlignVertical: TextAlignVertical.center,
                // The pill is the field: switch off everything the host's
                // input theme adds (fill, outline, padding).
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  fillColor: Colors.transparent,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  hintText: widget.hint,
                  hintMaxLines: 1,
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: c.ink3.withValues(alpha: 0.85),
                  ),
                  semanticCounterText: '',
                ),
              ).semanticsLabel(widget.semanticLabel ?? widget.hint),
            ),
            const SizedBox(width: 12),
            if (hasText)
              Semantics(
                button: true,
                label: context.ls.clear,
                excludeSemantics: true,
                child: InkResponse(
                  key: const Key('listening_search_clear'),
                  radius: 20,
                  onTap: () {
                    widget.controller.clear();
                    widget.onChanged?.call('');
                    _focus.requestFocus();
                  },
                  child: SizedBox.square(
                    dimension: 40,
                    child: Center(
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.tint22,
                        ),
                        child: Icon(
                          ListeningIcons.close,
                          size: 11,
                          color: c.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

extension on Widget {
  Widget semanticsLabel(String label) =>
      Semantics(textField: true, label: label, child: this);
}

/// Section title with an optional count and "See all".
class ListeningSectionHeader extends StatelessWidget {
  const ListeningSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.onSeeAll,
    this.action,
  });

  final String title;
  final int? count;
  final VoidCallback? onSeeAll;

  /// Replaces "See all" (e.g. "Clear all").
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    // Section padding 16 16 0, header margin 0 2 10. The header is as
    // tall as the title: "See all" keeps its 44px tap area but overlaps the
    // padding (CSS `margin-block: -14px`).
    final trailing =
        action ??
        (onSeeAll == null
            ? null
            : ListeningTextButton(
              label: context.ls.seeAll,
              onPressed: onSeeAll!,
            ));
    final titleText = Semantics(
      header: true,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          height: 1.25,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.08,
          color: c.ink,
        ),
      ),
    );
    final countText =
        count == null
            ? null
            : Text(
              '$count',
              style: TextStyle(
                fontSize: 13,
                color: c.ink3,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            // `.sec-h{justify-content:space-between;gap:12px}`: the title
            // takes the room, the count or action sits at the end.
            children: [
              Expanded(child: titleText),
              if (countText != null) ...[const SizedBox(width: 12), countText],
              // Room for the action, which is laid over the padding.
              if (trailing != null) const SizedBox(width: 12 + 44),
            ],
          ),
        ),
        if (trailing != null)
          PositionedDirectional(top: 4, end: 18, height: 44, child: trailing),
      ],
    );
  }
}

/// Accent text button with a 44 tap height.
class ListeningTextButton extends StatelessWidget {
  const ListeningTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.fontSize = 13,
    this.fontWeight = FontWeight.w500,
    this.padding = 4,
  });

  final String label;
  final VoidCallback? onPressed;
  final double fontSize;
  final FontWeight fontWeight;

  /// Side padding: 4 for "See all" (`.see`), 10 for bar buttons (`.txtb`).
  final double padding;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: fontWeight,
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

/// Centred text when a search has no result.
class ListeningNoHit extends StatelessWidget {
  const ListeningNoHit({super.key, required this.title, required this.sub});
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              height: 1.35,
              fontWeight: FontWeight.w600,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Text(
              sub,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.45, color: c.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// 40-tall tinted pill (secondary actions).
class ListeningPillButton extends StatelessWidget {
  const ListeningPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 40,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    return Semantics(
      button: true,
      // `.pill-s{border-radius:20px}`
      child: Material(
        color: c.tint12,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: c.accent),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                      ),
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

/// Full-width primary button (52 tall); [danger] makes it red.
class ListeningPrimaryButton extends StatelessWidget {
  const ListeningPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final bg = danger ? ListeningColors.danger : c.accent;
    final fg = danger ? Colors.white : c.onAccent;
    final radius = BorderRadius.circular(16);
    // `.btn{gap:10px;box-shadow:0 10px 22px -12px var(--accent)}` (red for
    // danger), no shadow when disabled.
    return Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              if (onPressed != null)
                BoxShadow(
                  color: bg,
                  offset: const Offset(0, 10),
                  // CSS blur 22.
                  blurRadius: 18.2,
                  spreadRadius: -12,
                ),
            ],
          ),
          child: Material(
            color: bg,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: onPressed,
              child: Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: fg),
                      const SizedBox(width: 10),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: fg,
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

/// Replaces the platform toast in tests (no plugin there).
@visibleForTesting
void Function(String message)? debugListeningToast;

/// The app's usual short popup (Fluttertoast). A new message replaces the
/// one showing, so two never stack.
void showListeningToast(BuildContext context, String message) {
  if (debugListeningToast case final hook?) {
    hook(message);
    return;
  }
  unawaited(_showPlatformToast(message));
}

Future<void> _showPlatformToast(String message) async {
  try {
    await Fluttertoast.cancel();
    await Fluttertoast.showToast(msg: message, toastLength: Toast.LENGTH_SHORT);
  } on MissingPluginException {
    // No platform toast (tests, unsupported platforms).
  }
}

/// Bottom sheet of the Listening screens: 24 top corners, a grab handle,
/// at most [ListeningTokens.maxSheetFraction] of the screen.
///
/// With [toEdge] the content goes down to the bottom edge: a list then ends
/// with [listeningSheetBottom] so its last row stays clear of it.
Future<T?> showListeningSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool toEdge = false,
}) {
  final maxHeight =
      MediaQuery.sizeOf(context).height * ListeningTokens.maxSheetFraction;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: ListeningColors.of(context).bg,
    barrierColor: ListeningColors.of(context).scrim,
    constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 640),
    // `.sheet{transition:transform 320ms var(--ease)}`
    sheetAnimationStyle: AnimationStyle(
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 320),
      curve: const Cubic(.2, .8, .2, 1),
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(ListeningTokens.radiusBottomSheet),
      ),
    ),
    builder:
        (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListeningGrabHandle(),
            Flexible(child: builder(context)),
            // `.sheet{padding-bottom:calc(8px + var(--sab))}`
            if (!toEdge) SizedBox(height: listeningSheetBottom(context)),
          ],
        ),
  );
}

/// Space under a sheet's content: 8 above the home indicator or the keyboard.
double listeningSheetBottom(BuildContext context) =>
    8 +
    math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewInsetsOf(context).bottom,
    );

/// A straight line with the weight and colour of the full player's chevron.
class ListeningGrabHandle extends StatelessWidget {
  const ListeningGrabHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Container(
      width: 36,
      height: 5,
      decoration: BoxDecoration(
        color: ListeningColors.of(context).handle,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// Sheet title row: optional back, title and sub, close.
class ListeningSheetHeader extends StatelessWidget {
  const ListeningSheetHeader({
    super.key,
    required this.title,
    this.sub,
    this.onBack,
  });

  final String title;
  final Widget? sub;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    // `.sheet .sh{gap:12px;padding:0 16px}`; with a back button the title
    // block is centred on it.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment:
            onBack != null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
        children: [
          if (onBack != null) ...[
            _SheetIconButton(
              key: const Key('listening_sheet_back'),
              icon: ListeningIcons.back,
              iconSize: 28,
              label: context.ls.back,
              onPressed: onBack!,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 4),
                  DefaultTextStyle.merge(
                    style: TextStyle(fontSize: 13, height: 1.45, color: c.ink3),
                    child: sub!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          _SheetIconButton(
            key: const Key('listening_sheet_close'),
            icon: ListeningIcons.close,
            iconSize: 24,
            label: context.ls.close,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}

/// 34px tinted circle in a 44 tap area (`.sheet .sh .ib`): not glass.
class _SheetIconButton extends StatelessWidget {
  const _SheetIconButton({
    super.key,
    required this.icon,
    required this.iconSize,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final double iconSize;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // `--ib-bg` / `--ib-ink`.
    final bg = dark ? const Color(0xFF1C182B) : const Color(0x1A490094);
    final ink = dark ? Colors.white : const Color(0xFF490094);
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
              width: 34,
              height: 34,
              decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
              child: Icon(icon, size: iconSize, color: ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centred confirm block of a sheet: icon circle, title, body, two buttons.
class ListeningConfirm extends StatelessWidget {
  const ListeningConfirm({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.onConfirm,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final iconColor = danger ? c.bad : c.accent;
    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // `.cf-ic.danger{background:rgba(198,40,40,.12)}`
                color: danger ? const Color(0x1FC62828) : c.tint12,
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            // `.cf{gap:8px}`; `.sheet h2` makes the title 20.
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.5, color: c.ink2),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: ListeningPillButton(
                    key: const Key('listening_confirm_cancel'),
                    label: context.ls.cancel,
                    height: 48,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ListeningPrimaryButton(
                    key: const Key('listening_confirm_ok'),
                    label: confirmLabel,
                    danger: danger,
                    height: 48,
                    onPressed: onConfirm,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shimmering placeholder block.
class ListeningSkeleton extends StatefulWidget {
  const ListeningSkeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 10,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  State<ListeningSkeleton> createState() => _ListeningSkeletonState();
}

class _ListeningSkeletonState extends State<ListeningSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `.sk`: a 400px `--sk` → `--sk-2` → `--sk` band, repeating, moving
    // from -200px to 200px in 1.3s; small blocks see only part of it.
    final c = ListeningColors.of(context);
    final a = c.sk;
    final b = c.sk2;
    return AnimatedBuilder(
      animation: _c,
      builder:
          (_, __) => Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [a, b, a],
                stops: const [0, 0.5, 1],
                tileMode: TileMode.repeated,
                transform: _Slide(_c.value),
              ),
              shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius:
                  widget.circle ? null : BorderRadius.circular(widget.radius),
            ),
          ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.t);
  final double t;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.identity()
        ..translateByDouble(bounds.left - 200 + 400 * t, 0, 0, 1)
        ..scaleByDouble(400 / bounds.width, 1, 1, 1)
        ..translateByDouble(-bounds.left, 0, 0, 1);
}

/// Three bars that bounce while [playing] and freeze when paused.
class ListeningEqualiser extends StatefulWidget {
  const ListeningEqualiser({
    super.key,
    required this.playing,
    this.color,
    this.size = 14,
    this.barWidth,
    this.gap,
  });

  final bool playing;
  final Color? color;

  /// Height; also the width unless [barWidth] and [gap] are given.
  final double size;

  /// Fixed bar width and gap (e.g. 3.5 and 3 on the Continue card).
  final double? barWidth;
  final double? gap;

  @override
  State<ListeningEqualiser> createState() => _ListeningEqualiserState();
}

class _ListeningEqualiserState extends State<ListeningEqualiser>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  void _sync() {
    final animate =
        widget.playing &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (animate && !_c.isAnimating) {
      _c.repeat();
    } else if (!animate && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ListeningEqualiser old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? ListeningColors.of(context).accent;
    return ExcludeSemantics(
      child: SizedBox(
        width:
            widget.barWidth != null && widget.gap != null
                ? widget.barWidth! * 3 + widget.gap! * 2
                : widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder:
              (_, __) => CustomPaint(
                painter: _EqPainter(
                  _c.value,
                  color,
                  frozen: !widget.playing,
                  barWidth: widget.barWidth,
                ),
              ),
        ),
      ),
    );
  }
}

class _EqPainter extends CustomPainter {
  _EqPainter(this.t, this.color, {this.frozen = false, this.barWidth});
  final double t;
  final Color color;
  final double? barWidth;

  /// Paused: every bar rests at 45% (prototype `.paused .eq i`).
  final bool frozen;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = barWidth ?? size.width / 5;
    final step = (size.width - w) / 2;
    for (var i = 0; i < 3; i++) {
      // `@keyframes eq{0%,100%{scaleY(.35)}50%{scaleY(1)}}` ease-in-out,
      // bars delayed by -.35s and -.7s.
      final p = (t + i * 0.35) % 1;
      final u = Curves.easeInOut.transform(p < 0.5 ? p * 2 : (1 - p) * 2);
      final h = size.height * (frozen ? 0.45 : 0.35 + 0.65 * u);
      final x = i * step;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, w, h),
          Radius.circular(w / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EqPainter old) =>
      old.t != t || old.color != color || old.frozen != frozen;
}

/// The 24px check circle of selection rows and the recitation sheet
/// (`.ck`). Off: a 1.75px ring in ink-3 at half opacity. On: an accent disc
/// with an on-accent tick and a 4px tint ring. Toggling cross-fades in
/// 180ms; with [intro] (selection mode just started) it pops in from 0.4
/// over 240ms (`ckIn`).
///
/// The `check` glyph is a solid disc with the tick cut out, so it is drawn
/// at full size in accent over an on-accent disc that shows through the tick.
class ListeningCheckCircle extends StatefulWidget {
  const ListeningCheckCircle({
    super.key,
    required this.checked,
    this.intro = false,
  });
  final bool checked;
  final bool intro;

  @override
  State<ListeningCheckCircle> createState() => _ListeningCheckCircleState();
}

class _ListeningCheckCircleState extends State<ListeningCheckCircle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: widget.intro ? 0 : 1,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _intro,
    curve: const Cubic(.2, .8, .2, 1),
  );

  @override
  void initState() {
    super.initState();
    if (widget.intro) _intro.forward();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final checked = widget.checked;
    return FadeTransition(
      opacity: _curve,
      child: ScaleTransition(
        scale: Tween(begin: 0.4, end: 1.0).animate(_curve),
        child: SizedBox.square(
          dimension: 24,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child:
                checked
                    ? DecoratedBox(
                      key: const ValueKey(true),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: c.tint22, spreadRadius: 4),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: c.onAccent,
                            ),
                          ),
                          Icon(ListeningIcons.check, size: 24, color: c.accent),
                        ],
                      ),
                    )
                    : DecoratedBox(
                      key: const ValueKey(false),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c.ink3.withValues(alpha: 0.5),
                          width: 1.75,
                        ),
                      ),
                      child: const SizedBox.expand(),
                    ),
          ),
        ),
      ),
    );
  }
}

/// Shrinks while pressed (CSS `:active{transform:scale(…)}`, .14s) and taps
/// without a ripple.
class ListeningPressScale extends StatefulWidget {
  const ListeningPressScale({
    super.key,
    required this.child,
    required this.onTap,
    this.scale = 0.95,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<ListeningPressScale> createState() => _ListeningPressScaleState();
}

class _ListeningPressScaleState extends State<ListeningPressScale> {
  bool _down = false;

  void _set(bool down) {
    if (widget.onTap != null && down != _down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? widget.scale : 1,
      duration: const Duration(milliseconds: 140),
      child: widget.child,
    ),
  );
}
