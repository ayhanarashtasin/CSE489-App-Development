import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../applications/presentation/candidate_applications_screen.dart';
import '../../auth/application/session_controller.dart';

/// H05 HR Applicant List scoped to a job with status filter & search.
class HrApplicantsScreen extends ConsumerStatefulWidget {
  const HrApplicantsScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<HrApplicantsScreen> createState() => _HrApplicantsScreenState();
}

class _HrApplicantsScreenState extends ConsumerState<HrApplicantsScreen> {
  ApplicationStatus? _statusFilter;
  String _search = '';
  bool _loading = true;
  String? _error;
  Job? _job;
  List<Application> _apps = const <Application>[];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(recruitmentRepositoryProvider);
    final jobRes = await repo.getJob(session, widget.jobId);
    final appsRes = await repo.listApplications(
      session,
      jobId: widget.jobId,
      status: _statusFilter,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      _job = jobRes.valueOrNull;
      if (appsRes is Success<List<Application>>) {
        var list = appsRes.value;
        if (_search.trim().isNotEmpty) {
          final needle = _search.trim().toLowerCase();
          list = list
              .where(
                (a) =>
                    a.candidateName.toLowerCase().contains(needle) ||
                    a.applicationId.toLowerCase().contains(needle),
              )
              .toList();
        }
        _apps = list;
      } else if (appsRes is Failure<List<Application>>) {
        _error = appsRes.failure.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());

    return Scaffold(
      appBar: AppBar(title: Text(_job?.title ?? 'Applicants')),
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
              hintText: 'Search by candidate name or ID',
              filters: const <String>[
                'pendingReview',
                'clarificationRequested',
                'approved',
                'examInvited',
                'resultsReady',
                'interviewShortlisted',
                'declined',
              ],
              selectedFilter: _statusFilter?.name,
              onSearchChanged: (q) {
                _search = q;
                _load();
              },
              onFilterSelected: (val) {
                setState(() {
                  _statusFilter = val == null
                      ? null
                      : ApplicationStatus.values.byName(val);
                });
                _load();
              },
            ),
          ),
          Expanded(
            child: AsyncStateView<List<Application>>(
              isLoading: _loading,
              data: _apps,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: 'No applicants match this filter',
              emptySubtitle:
                  'Applications submitted for this role will appear here.',
              builder: (context, apps) => RefreshIndicator(
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: apps.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, idx) {
                    final app = apps[idx];
                    return Card(
                      child: ListTile(
                        key: ValueKey<String>('applicant_${app.applicationId}'),
                        contentPadding: const EdgeInsets.all(AppSpacing.lg),
                        title: Text(app.candidateName),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('ID: ${app.applicationId}'),
                              const SizedBox(height: 6),
                              StatusChip(
                                label: app.status.name,
                                tone: statusToneForApplication(app.status),
                              ),
                            ],
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(
                          '/hr/applications/${app.applicationId}',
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
