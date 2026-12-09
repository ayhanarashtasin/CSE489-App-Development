import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/security/deep_link_validator.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';

/// S05 Candidate Jobs Discovery screen with search, category filter, and demo link opener.
class CandidateJobsScreen extends ConsumerStatefulWidget {
  const CandidateJobsScreen({super.key});

  @override
  ConsumerState<CandidateJobsScreen> createState() =>
      _CandidateJobsScreenState();
}

class _CandidateJobsScreenState extends ConsumerState<CandidateJobsScreen> {
  JobCategory? _category;
  String _search = '';
  bool _loading = true;
  String? _error;
  List<Job> _jobs = const <Job>[];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .listJobs(session, category: _category, search: _search);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is Success<List<Job>>) {
        _jobs = res.value;
      } else if (res is Failure<List<Job>>) {
        _error = res.failure.message;
      }
    });
  }

  Future<void> _openDemoLinkDialog() async {
    final ctrl = TextEditingController(
      text: 'https://example.invalid/apply/job_demo_tech_01',
    );
    String? errText;
    final jobId = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Open Invitation Link'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Paste an HR demo link (https://example.invalid/apply/<id>) '
                'or app route (/apply/<id>). No public browser form is hosted.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: ctrl,
                decoration: InputDecoration(
                  labelText: 'Invitation Link',
                  errorText: errText,
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = DeepLinkValidator.parseJobIdFromLink(ctrl.text);
                if (parsed == null) {
                  setDialogState(() {
                    errText = 'Malformed or disallowed link. Use https://example.invalid/apply/<jobId>.';
                  });
                  return;
                }
                Navigator.of(ctx).pop(parsed);
              },
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (jobId != null && mounted) {
      await context.push('/candidate/jobs/$jobId');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Open Jobs'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Open invitation link',
            onPressed: _openDemoLinkDialog,
            icon: const Icon(Icons.link),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: SearchFilterBar(
              hintText: 'Search open roles',
              filters: const <String>['technical', 'business'],
              selectedFilter: _category?.name,
              onSearchChanged: (q) {
                _search = q;
                _load();
              },
              onFilterSelected: (v) {
                setState(() {
                  _category = v == null ? null : JobCategory.values.byName(v);
                });
                _load();
              },
            ),
          ),
          Expanded(
            child: AsyncStateView<List<Job>>(
              isLoading: _loading,
              data: _jobs,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: 'No open roles found',
              emptySubtitle:
                  'Try another search or paste an invitation link from HR.',
              emptyActionLabel: 'Open invitation link',
              onEmptyAction: _openDemoLinkDialog,
              builder: (context, jobs) => RefreshIndicator(
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: jobs.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, idx) {
                    final job = jobs[idx];
                    final localDeadline = job.applicationDeadlineUtc.toLocal();
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.cardRadius,
                        ),
                        onTap: () =>
                            context.push('/candidate/jobs/${job.jobId}'),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      job.title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                  StatusChip(
                                    label: job.category.name,
                                    tone: StatusTone.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                job.organizationName,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                job.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                'Closes ${localDeadline.toString().substring(0, 16)} (${localDeadline.timeZoneName})',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
