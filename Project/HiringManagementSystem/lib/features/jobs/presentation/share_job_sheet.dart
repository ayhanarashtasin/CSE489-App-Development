import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/security/deep_link_validator.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';

/// H04 Share job modal displaying clearly labeled example.invalid demo link.
Future<void> showShareJobSheet(BuildContext context, Job job) {
  final link = DeepLinkValidator.formatDemoJobLink(job.jobId);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Share Job Invitation',
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(job.title, style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            title: 'Simulated Demo Link (Not a Live Web Portal)',
            message:
                'No public browser application form is hosted in this version. '
                'Candidates can paste this example.invalid link inside the '
                'Android app to open the role.',
            tone: StatusTone.info,
          ),
          const SizedBox(height: AppSpacing.md),
          SelectableText(
            link,
            style: Theme.of(ctx).textTheme.bodyMedium
                ?.copyWith(fontFamily: 'monospace'),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Demo link copied.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy link'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    await SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Apply for ${job.title} in GradGate (Android Demo): $link',
                      ),
                    );
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('Share'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
