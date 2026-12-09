import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';

/// S14 Submission Confirmation screen displaying authoritative receipt details.
class SubmissionConfirmationScreen extends StatelessWidget {
  const SubmissionConfirmationScreen({
    required this.attemptId,
    this.receipt,
    super.key,
  });

  final String attemptId;
  final SubmissionReceipt? receipt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Submission Recorded'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Icon(
              Icons.check_circle_outline,
              size: 56,
              color: context.semanticColors.success,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Your assessment attempt has been finalized',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    KeyValueRow(
                      label: 'Receipt ID',
                      value: receipt?.receiptId ?? 'rcpt_$attemptId',
                    ),
                    KeyValueRow(
                      label: 'Final status',
                      value: receipt?.finalState.name ?? 'submitted',
                    ),
                    if (receipt != null) ...<Widget>[
                      KeyValueRow(
                        label: 'Submitted at',
                        value: receipt!.submittedAtUtc
                            .toLocal()
                            .toString()
                            .substring(0, 16),
                      ),
                      KeyValueRow(
                        label: 'Questions answered',
                        value:
                            '${receipt!.answeredCount} / ${receipt!.totalQuestions}',
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              title: 'Results Pending HR Release',
              message:
                  'Scores remain withheld until HR completes review and '
                  'publishes results. You will receive an in-app notification '
                  'once your result is released.',
              tone: StatusTone.info,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppPrimaryButton(
              label: 'Check Result Status',
              onPressed: () => context.push('/candidate/results/$attemptId'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: () => context.go('/candidate/home'),
              child: const Text('Return to Candidate Home'),
            ),
          ],
        ),
      ),
    );
  }
}
