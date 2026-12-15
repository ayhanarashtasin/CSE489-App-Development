import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';

/// Calm, non-shimmer Estely skeleton placeholder for loading lists/cards.
class SkeletonList extends StatelessWidget {
  const SkeletonList({this.itemCount = 3, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final fill = context.estely.surfaceAlt;
    return Semantics(
      label: 'Loading content',
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.space20,
          AppSpacing.lg,
          AppSpacing.space20,
          104,
        ),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) => Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  height: 18,
                  width: 180,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  height: 14,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  height: 14,
                  width: 140,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified loading / empty / error / content view with Estely `72dp` empty icon circle.
class AsyncStateView<T> extends StatelessWidget {
  const AsyncStateView({
    required this.isLoading,
    required this.data,
    required this.builder,
    this.errorMessage,
    this.onRetry,
    this.isEmpty,
    this.emptyTitle = 'Nothing here yet',
    this.emptySubtitle = 'Records will appear here once created.',
    this.emptyActionLabel,
    this.onEmptyAction,
    super.key,
  });

  final bool isLoading;
  final T? data;
  final Widget Function(BuildContext context, T data) builder;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final bool Function(T data)? isEmpty;
  final String emptyTitle;
  final String emptySubtitle;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    if (isLoading && data == null) {
      return const SkeletonList();
    }
    if (errorMessage != null && data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: context.semanticColors.errorContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline,
                  size: 34,
                  color: context.semanticColors.error,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final value = data;
    if (value == null || (isEmpty != null && isEmpty!(value))) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical: 40,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: estely.sage,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inbox_outlined,
                  size: 32,
                  color: estely.brand,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                emptyTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (emptyActionLabel != null &&
                  onEmptyAction != null) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onEmptyAction,
                  child: Text(emptyActionLabel!),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return builder(context, value);
  }
}
