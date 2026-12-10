import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../extensions/theme_extension.dart';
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
                  iconSize: 22,
                  semanticLabel: context.ls.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
            const SizedBox(width: 4),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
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
            const SizedBox(width: 14),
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
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: widget.hint,
                  hintStyle: TextStyle(fontSize: 15, color: c.ink3),
                  semanticCounterText: '',
                ),
              ).semanticsLabel(widget.semanticLabel ?? widget.hint),
            ),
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
              )
            else
              const SizedBox(width: 12),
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
    // Section padding 16 16 0, header margin 0 2 10.
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Semantics(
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
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: 6),
            Text('$count', style: TextStyle(fontSize: 13, color: c.ink3)),
          ],
          const Spacer(),
          if (action != null)
            action!
          else if (onSeeAll != null)
            ListeningTextButton(label: context.ls.seeAll, onPressed: onSeeAll!),
        ],
      ),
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
  });

  final String label;
  final VoidCallback? onPressed;
  final double fontSize;
  final FontWeight fontWeight;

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
            padding: const EdgeInsets.symmetric(horizontal: 6),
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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: c.ink3),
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
      child: Material(
        color: c.tint12,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 16, color: c.accent),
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
    return Opacity(
      opacity: onPressed == null ? 0.4 : 1,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPressed,
            child: SizedBox(
              height: height,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: fg),
                    const SizedBox(width: 8),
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
    );
  }
}

OverlayEntry? _toast;
Timer? _toastTimer;

/// Short message above the mini player and navbar, for 2.6 seconds. Also
/// announced to screen readers.
void showListeningToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _toastTimer?.cancel();
  _toast?.remove();
  final scheme = context.colorScheme;
  final bottom = MediaQuery.paddingOf(context).bottom + 158;
  _toast = OverlayEntry(
    builder:
        (_) => Positioned(
          left: 16,
          right: 16,
          bottom: bottom,
          child: IgnorePointer(
            child: Center(
              child: Material(
                color: scheme.onSurface,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Text(
                    message,
                    key: const Key('listening_toast'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: scheme.surface),
                  ),
                ),
              ),
            ),
          ),
        ),
  );
  overlay.insert(_toast!);
  // ignore: deprecated_member_use, the replacement needs Flutter 3.35.
  SemanticsService.announce(message, Directionality.of(context));
  _toastTimer = Timer(const Duration(milliseconds: 2600), () {
    _toast?.remove();
    _toast = null;
  });
}

/// Bottom sheet of the Listening screens: 24 top corners, a grab handle,
/// at most the screen minus the status bar minus 40.
Future<T?> showListeningSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final media = MediaQuery.of(context);
  final maxHeight = media.size.height - media.padding.top - 40;
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colorScheme.surface,
    barrierColor: const Color(0x6B120A1E),
    constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 640),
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
          ],
        ),
  );
}

class ListeningGrabHandle extends StatelessWidget {
  const ListeningGrabHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: ListeningColors.of(context).tint22,
        borderRadius: BorderRadius.circular(2),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onBack != null) ...[
            GlassIconButton(
              key: const Key('listening_sheet_back'),
              icon: ListeningIcons.back,
              size: ListeningTokens.headerIcon,
              semanticLabel: context.ls.back,
              onPressed: onBack!,
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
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
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: TextStyle(fontSize: 13, color: c.ink3),
                      child: sub!,
                    ),
                  ],
                ],
              ),
            ),
          ),
          GlassIconButton(
            key: const Key('listening_sheet_close'),
            icon: ListeningIcons.close,
            size: ListeningTokens.headerIcon,
            semanticLabel: context.ls.close,
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: danger ? c.bad.withValues(alpha: 0.12) : c.tint12,
              ),
              child: Icon(icon, size: 24, color: iconColor),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: c.ink2),
            ),
            const SizedBox(height: 20),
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
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    final a = c.tint7;
    final b = c.raise;
    return AnimatedBuilder(
      animation: _c,
      builder:
          (_, __) => Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Color.lerp(a, b, _c.value),
              shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
              borderRadius:
                  widget.circle ? null : BorderRadius.circular(widget.radius),
            ),
          ),
    );
  }
}

/// Three bars that bounce while [playing] and freeze when paused.
class ListeningEqualiser extends StatefulWidget {
  const ListeningEqualiser({
    super.key,
    required this.playing,
    this.color,
    this.size = 14,
  });

  final bool playing;
  final Color? color;
  final double size;

  @override
  State<ListeningEqualiser> createState() => _ListeningEqualiserState();
}

class _ListeningEqualiserState extends State<ListeningEqualiser>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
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
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _EqPainter(_c.value, color)),
        ),
      ),
    );
  }
}

class _EqPainter extends CustomPainter {
  _EqPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width / 5;
    for (var i = 0; i < 3; i++) {
      final phase = (t + i * 0.27) * 2 * math.pi;
      final h = size.height * (0.35 + 0.65 * (0.5 + 0.5 * math.sin(phase)));
      final x = i * 2 * w;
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
  bool shouldRepaint(_EqPainter old) => old.t != t || old.color != color;
}
