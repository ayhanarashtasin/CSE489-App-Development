import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import 'form_builder_screen.dart';

/// One job in the "Create link" tab: shows whether its form link exists and
/// is open, and opens the form builder.
class FormLinkTile extends ConsumerWidget {
  const FormLinkTile({required this.job, required this.canEdit, super.key});

  final Job job;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = ref.watch(applicationFormProvider(job.jobId));
    final (subtitle, chip) = switch (form) {
      AsyncLoading() => (const Text('Checking…'), null as StatusChip?),
      AsyncError() => (const Text('Could not load the form.'), null),
      AsyncData(value: null) => (
        Text(
          canEdit
              ? 'No form yet. Tap to build the form and get a link.'
              : 'No form yet. Your HR manager creates application links.',
        ),
        null,
      ),
      AsyncData(:final value?) => (
        Text(
          '${value.fields.length + 4} questions · pass mark '
          '${value.screening.passScore}',
        ),
        value.isOpen
            ? const StatusChip(
                label: 'Link open',
                tone: StatusTone.success,
                icon: Icons.link,
              )
            : const StatusChip(
                label: 'Link closed',
                tone: StatusTone.neutral,
                icon: Icons.link_off,
              ),
      ),
    };
    return ListTile(
      leading: const Icon(Icons.dynamic_form_outlined),
      title: Text(job.title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          subtitle,
          if (chip != null) ...[const SizedBox(height: 4), chip],
        ],
      ),
      isThreeLine: chip != null,
      trailing: const Icon(Icons.chevron_right),
      onTap: !canEdit || form.isLoading
          ? null
          : () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      FormBuilderScreen(job: job, existing: form.asData?.value),
                ),
              );
              ref.invalidate(applicationFormProvider(job.jobId));
            },
    );
  }
}
