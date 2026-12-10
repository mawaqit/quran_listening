import 'package:flutter/material.dart';

import 'listening_tokens.dart';

/// Centered message for empty lists, "nothing found" and offline states.
class ListeningEmptyState extends StatelessWidget {
  const ListeningEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.ringed = false,
  });

  /// The Reciters screen's version (`.rempty`): a 68px disc with an 8px
  /// halo and a larger icon. Otherwise `.empty`: a 64px disc, lower down.
  final bool ringed;

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = ListeningColors.of(context);
    // `.rempty`: padding 48 28 0. `.empty`: padding 72 32 0. Gap 8.
    final disc = ringed ? 68.0 : 64.0;
    return Padding(
      padding:
          ringed
              ? const EdgeInsets.fromLTRB(28, 48, 28, 0)
              : const EdgeInsets.fromLTRB(32, 72, 32, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: disc,
            height: disc,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.tint12,
              boxShadow: [
                if (ringed) BoxShadow(color: c.tint7, spreadRadius: 8),
              ],
            ),
            child: Icon(icon, size: ringed ? 26 : 20, color: c.accent),
          ),
          SizedBox(height: ringed ? 16 : 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: ringed ? 270 : 280),
              child: Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.5, color: c.ink3),
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}
