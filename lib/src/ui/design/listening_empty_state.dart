import 'package:flutter/material.dart';

import '../../extensions/theme_extension.dart';
import 'listening_tokens.dart';

/// Centered message for empty lists, "nothing found" and offline states.
class ListeningEmptyState extends StatelessWidget {
  const ListeningEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = ListeningColors.of(context);
    final muted = context.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ListeningTokens.gapXL,
        vertical: ListeningTokens.gapXL,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.tint12,
            ),
            child: Icon(icon, size: 26, color: colors.accent),
          ),
          const SizedBox(height: ListeningTokens.gapL),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: ListeningTokens.gapS),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: muted,
                fontSize: ListeningTokens.subtitleSize,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: ListeningTokens.gapL),
            action!,
          ],
        ],
      ),
    );
  }
}
