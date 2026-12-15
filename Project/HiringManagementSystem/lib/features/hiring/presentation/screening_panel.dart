import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/status_chip.dart';
import '../data/hiring_api.dart';
import '../domain/form_models.dart';

final screeningProvider = FutureProvider.autoDispose
    .family<ScreeningDetail?, String>((ref, applicationId) async {
      final api = await ref.watch(hiringApiProvider.future);
      return api.getScreening(applicationId);
    }, retry: (_, _) => null);

/// AI screening result for one applicant: score, evidence per requirement,
/// HR rule results and the parsed CV profile. Suggestions only; HR decides.
class ScreeningPanel extends ConsumerStatefulWidget {
  const ScreeningPanel({
    required this.applicationId,
    required this.jobId,
    this.onChanged,
    super.key,
  });

  final String applicationId;
  final String jobId;

  /// Called after screening was (re)run so lists can refresh.
  final VoidCallback? onChanged;

  @override
  ConsumerState<ScreeningPanel> createState() => _ScreeningPanelState();
}

class _ScreeningPanelState extends ConsumerState<ScreeningPanel> {
  bool _running = false;
  String? _error;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.runScreening(widget.jobId, retry: true);
      ref.invalidate(screeningProvider(widget.applicationId));
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppFailure
              ? error.message
              : 'Could not run screening. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = ref.watch(screeningProvider(widget.applicationId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Text('AI screening', style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            switch (result) {
              AsyncLoading() => const LinearProgressIndicator(),
              AsyncError() => Text(
                'Could not load the screening result.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
              AsyncData(value: null) => const Text(
                'This application did not come through a form link, so it was not screened.',
              ),
              AsyncData(:final value?) => _body(theme, value),
            },
            if (_error case final message?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              'AI results are suggestions based on the CV text. People make the hiring decisions.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(ThemeData theme, ScreeningDetail detail) {
    switch (detail.status) {
      case 'queued':
      case 'processing':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              detail.status == 'queued'
                  ? 'Waiting to be screened.'
                  : 'Screening is in progress…',
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: _running ? null : _run,
              icon: const Icon(Icons.play_arrow),
              label: Text(_running ? 'Screening…' : 'Screen now'),
            ),
          ],
        );
      case 'failed':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              detail.error ?? 'Screening failed.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.tonalIcon(
              onPressed: _running ? null : _run,
              icon: const Icon(Icons.refresh),
              label: Text(_running ? 'Screening…' : 'Try again'),
            ),
          ],
        );
      case 'unreadable':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusChip(
              label: 'CV could not be read',
              tone: StatusTone.warning,
              icon: Icons.document_scanner_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'The CV has no readable text (it may be a scan or an image). Please review the original CV yourself.',
            ),
            ..._rules(theme, detail),
          ],
        );
      default:
        return _done(theme, detail);
    }
  }

  List<Widget> _rules(ThemeData theme, ScreeningDetail detail) {
    final semantic = context.semanticColors;
    return [
      if (detail.rules.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        Text('Your rules', style: theme.textTheme.titleSmall),
        for (final rule in detail.rules)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              rule.passed ? Icons.check_circle : Icons.cancel_outlined,
              color: rule.passed ? semantic.success : semantic.error,
            ),
            title: Text(rule.label),
            subtitle: Text(
              rule.value == null
                  ? 'No answer given'
                  : 'Applicant answered: ${rule.value}',
            ),
          ),
      ],
    ];
  }

  Widget _done(ThemeData theme, ScreeningDetail detail) {
    final score = detail.score;
    final recommended = detail.recommendation == 'shortlist';
    final profile = detail.profile;
    final education = (profile['education'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    final skills = (profile['skills'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .take(14);
    final experience = (profile['experience'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Semantics(
              label: 'Match score ${score ?? 'not available'} percent',
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: recommended
                      ? context.semanticColors.successContainer
                      : context.estely.sage,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  score == null ? '—' : '$score%',
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: recommended
                        ? context.semanticColors.success
                        : context.estely.ink,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  StatusChip(
                    label: recommended ? 'Recommended' : 'Review manually',
                    tone: recommended ? StatusTone.success : StatusTone.neutral,
                    icon: recommended
                        ? Icons.thumb_up_outlined
                        : Icons.visibility_outlined,
                  ),
                  if (detail.shortlistSource == 'ai')
                    const StatusChip(
                      label: 'Shortlisted by AI score',
                      tone: StatusTone.info,
                      icon: Icons.auto_awesome,
                    ),
                ],
              ),
            ),
          ],
        ),
        if (detail.shortlistSource == 'ai')
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              'This applicant reached your pass mark and was moved to Shortlisted. You can still reject them.',
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text('Requirements', style: theme.textTheme.titleSmall),
        if (detail.findings.isEmpty)
          const Text('This job has no requirements to compare.'),
        for (final finding in detail.findings) _finding(theme, finding),
        ..._rules(theme, detail),
        if (education.isNotEmpty ||
            skills.isNotEmpty ||
            experience.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('CV profile (read by AI)', style: theme.textTheme.titleSmall),
          for (final item in education)
            Text(
              [
                item['degree'],
                item['field'],
                item['institution'],
                if (item['endYear'] != null) '${item['endYear']}',
                if ((item['gpa'] ?? '').toString().isNotEmpty)
                  'GPA ${item['gpa']}',
              ].where((v) => v != null && '$v'.isNotEmpty).join(' · '),
            ),
          for (final item in experience)
            Text(
              [
                item['title'],
                item['organization'],
                if (item['months'] != null) '${item['months']} months',
              ].where((v) => v != null && '$v'.isNotEmpty).join(' · '),
            ),
          if (skills.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final skill in skills)
                    Chip(
                      label: Text(skill),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _finding(ThemeData theme, ScreeningFinding finding) {
    final semantic = context.semanticColors;
    final (icon, color, caption) = switch (finding.status) {
      FindingStatus.evidenced => (
        Icons.check_circle,
        semantic.success,
        'Evidence found',
      ),
      FindingStatus.mentioned => (
        Icons.check_circle_outline,
        semantic.success,
        'Mentioned',
      ),
      FindingStatus.notFound => (
        Icons.remove_circle_outline,
        semantic.neutral,
        'Not found in the CV text',
      ),
      FindingStatus.needsReview => (
        Icons.help_outline,
        semantic.warning,
        'Please check the CV',
      ),
    };
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color),
      title: Text(
        '${finding.label}${finding.type == 'required' ? '' : ' (preferred)'}',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption),
          if (finding.excerpt case final quote?)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.estely.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.estely.line),
              ),
              child: Text(
                '“$quote”${finding.page == null ? '' : ' · page ${finding.page}'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: context.estely.ink,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
