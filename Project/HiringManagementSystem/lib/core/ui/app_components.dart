import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import 'status_chip.dart';

/// Accessible Estely pill primary button (>= 48 dp height) that prevents double-taps while [busy].
class AppPrimaryButton extends StatelessWidget {
  const AppPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.destructive = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = destructive
        ? FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          )
        : null;

    final child = AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : EstelyMotion.pressOut,
      child: busy
          ? const SizedBox(
              key: ValueKey<String>('busy'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              key: ValueKey<String>(label),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 18),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
    );

    return FilledButton(
      style: style,
      onPressed: busy ? null : onPressed,
      child: child,
    );
  }
}

/// Accessible contextual banner with Estely rounded card geometry and semantic tint.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    required this.title,
    required this.message,
    this.tone = StatusTone.info,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final StatusTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final (Color fg, Color bg, IconData icon) = switch (tone) {
      StatusTone.success => (
        semantic.success,
        semantic.successContainer,
        Icons.check_circle_outline,
      ),
      StatusTone.warning => (
        semantic.warning,
        semantic.warningContainer,
        Icons.warning_amber_rounded,
      ),
      StatusTone.error => (
        semantic.error,
        semantic.errorContainer,
        Icons.error_outline,
      ),
      StatusTone.info => (
        semantic.info,
        semantic.infoContainer,
        Icons.info_outline,
      ),
      StatusTone.neutral => (
        semantic.neutral,
        semantic.neutralContainer,
        Icons.info_outline,
      ),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: fg),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(foregroundColor: fg),
                child: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Responsive key/value display row that wraps cleanly at 360 dp & 200% text.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: 2,
        children: <Widget>[
          Text('$label:', style: theme.textTheme.labelLarge),
          Text(value, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Reusable Estely pill search bar + horizontal pill filter chips.
class SearchFilterBar extends StatelessWidget {
  const SearchFilterBar({
    required this.hintText,
    required this.onSearchChanged,
    this.initialQuery = '',
    this.filters = const <String>[],
    this.selectedFilter,
    this.onFilterSelected,
    super.key,
  });

  final String hintText;
  final ValueChanged<String> onSearchChanged;
  final String initialQuery;
  final List<String> filters;
  final String? selectedFilter;
  final ValueChanged<String?>? onFilterSelected;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          initialValue: initialQuery,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
              borderSide: BorderSide(color: estely.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
              borderSide: BorderSide(color: estely.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
              borderSide: BorderSide(color: estely.brand, width: 2),
            ),
          ),
        ),
        if (filters.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: FilterChip(
                    label: const Text('All'),
                    selected: selectedFilter == null,
                    onSelected: (_) => onFilterSelected?.call(null),
                  ),
                ),
                ...filters.map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: FilterChip(
                      label: Text(f),
                      selected: selectedFilter == f,
                      onSelected: (selected) =>
                          onFilterSelected?.call(selected ? f : null),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Accessible confirmation dialog for irreversible or sensitive actions.
Future<bool> showConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        AppPrimaryButton(
          label: confirmLabel,
          destructive: destructive,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return result ?? false;
}
