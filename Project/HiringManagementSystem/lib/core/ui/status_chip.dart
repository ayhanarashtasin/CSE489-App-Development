import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

enum StatusTone { neutral, info, success, warning, error }

/// Accessible Estely pill status chip pairing color, icon, and text (never color-only).
class StatusChip extends StatelessWidget {
  const StatusChip({
    required this.label,
    required this.tone,
    this.icon,
    super.key,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final (Color fg, Color bg, IconData defaultIcon) = switch (tone) {
      StatusTone.success => (
        colors.success,
        colors.successContainer,
        Icons.check_circle_outline,
      ),
      StatusTone.warning => (
        colors.warning,
        colors.warningContainer,
        Icons.warning_amber_rounded,
      ),
      StatusTone.error => (
        colors.error,
        colors.errorContainer,
        Icons.error_outline,
      ),
      StatusTone.info => (
        colors.info,
        colors.infoContainer,
        Icons.info_outline,
      ),
      StatusTone.neutral => (
        colors.neutral,
        colors.neutralContainer,
        Icons.circle_outlined,
      ),
    };

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Status: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon ?? defaultIcon, size: 14, color: fg),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: fg, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
