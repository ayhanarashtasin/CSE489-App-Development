import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../jobs/data/connected_jobs_repository.dart';
import '../../hiring/presentation/form_link_tile.dart';
import '../../hiring/presentation/job_applicants_screen.dart';
import '../../jobs/presentation/job_editor_screen.dart';
import '../application/connected_recruitment_providers.dart';
import '../data/connected_recruitment_reads.dart';

class ConnectedRecruitmentWorkspace extends ConsumerStatefulWidget {
  const ConnectedRecruitmentWorkspace({
    required this.session,
    required this.onSignOut,
    super.key,
  });

  final UserSession session;
  final VoidCallback onSignOut;

  @override
  ConsumerState<ConnectedRecruitmentWorkspace> createState() =>
      _ConnectedRecruitmentWorkspaceState();
}

class _ConnectedRecruitmentWorkspaceState
    extends ConsumerState<ConnectedRecruitmentWorkspace> {
  static const _pageSize = ConnectedJobsRepository.pageSize;
  var _section = 0;
  var _offset = 0;

  bool get _isHr => widget.session.role.isHr;
  bool get _canManageJobs => widget.session.role == UserRole.hrManager;

  @override
  Widget build(BuildContext context) {
    final canLoadJobs = ref.watch(connectedJobsRepositoryProvider).hasValue;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_section) {
          0 => _isHr ? 'Recruitment jobs' : 'Open jobs',
          1 => 'Create link',
          2 => _isHr ? 'Applicant queue' : 'My applications',
          3 => 'Inbox',
          _ => 'Account',
        }),
        actions: [
          if (_section == 0 && _canManageJobs)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'New job',
              onPressed: canLoadJobs ? () => _editJob() : null,
            ),
        ],
      ),
      body: SafeArea(
        child: switch (_section) {
          0 => _jobList(),
          1 => _links(),
          2 => _applications(),
          3 => _inbox(),
          _ => _account(),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _section,
        onDestinationSelected: (index) => setState(() {
          _section = index;
          _offset = 0;
        }),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.work_outline),
            label: 'Jobs',
          ),
          const NavigationDestination(
            icon: Icon(Icons.add_link),
            label: 'Links',
          ),
          NavigationDestination(
            icon: const Icon(Icons.description_outlined),
            label: _isHr ? 'Applicants' : 'Applications',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            label: 'Inbox',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Account',
          ),
        ],
      ),
    );
  }

  Widget _jobList() {
    final provider = connectedJobsPageProvider(_offset);
    return _page(
      ref.watch(provider),
      emptyTitle: _isHr
          ? 'No assigned jobs on this page'
          : 'No open jobs on this page',
      retry: () => ref.invalidate(provider),
      tile: (job) => ListTile(
        title: Text(job.title),
        subtitle: Text(
          '${_label(job.category.name)} · ${_label(job.status.name)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openJob(job),
      ),
    );
  }

  /// "Create link": one application form and public link per job.
  Widget _links() {
    final provider = connectedJobsPageProvider(_offset);
    return _page(
      ref.watch(provider),
      emptyTitle: 'Create a job first',
      emptySubtitle:
          'Add a job in the Jobs tab, then come back to build its '
          'application form and share the link.',
      retry: () => ref.invalidate(provider),
      tile: (job) => FormLinkTile(job: job, canEdit: _canManageJobs),
    );
  }

  Widget _applications() {
    if (_isHr) {
      final jobs = connectedJobsPageProvider(_offset);
      return _page(
        ref.watch(jobs),
        emptyTitle: 'No jobs to review yet',
        retry: () => ref.invalidate(jobs),
        tile: (job) => ListTile(
          leading: const Icon(Icons.people_alt_outlined),
          title: Text(job.title),
          subtitle: Text('${_label(job.status.name)} · review applicants'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openApplicants(job),
        ),
      );
    }
    final provider = connectedApplicationsPageProvider(_offset);
    return _page(
      ref.watch(provider),
      emptyTitle: 'No applications on this page',
      retry: () => ref.invalidate(provider),
      tile: (item) => ListTile(
        title: Text(item.jobTitle),
        subtitle: Text(
          [
            _label(item.status.name),
            if (_isHr) item.id,
            ?item.clarification,
          ].join('\n'),
        ),
      ),
    );
  }

  Widget _inbox() {
    final provider = connectedInboxPageProvider(_offset);
    return _page(
      ref.watch(provider),
      emptyTitle: 'No messages on this page',
      retry: () => ref.invalidate(provider),
      tile: (item) => ListTile(
        title: Text(item.title),
        subtitle: Text(item.message),
        trailing: item.isRead
            ? null
            : IconButton(
                onPressed: () => _markRead(item),
                icon: const Icon(Icons.mark_email_read_outlined),
                tooltip: 'Mark as read',
              ),
      ),
    );
  }

  Widget _account() => ListView(
    padding: const EdgeInsets.all(AppSpacing.lg),
    children: [
      Text(
        _label(widget.session.role.name),
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: AppSpacing.sm),
      if (widget.session.displayName != widget.session.email)
        Text(widget.session.displayName),
      Text(widget.session.email),
      if (widget.session.organizationName case final name?) Text(name),
      const SizedBox(height: AppSpacing.lg),
      OutlinedButton(
        onPressed: widget.onSignOut,
        child: const Text('Sign out'),
      ),
    ],
  );

  Widget _page<T>(
    AsyncValue<List<T>> page, {
    required String emptyTitle,
    required VoidCallback retry,
    required Widget Function(T) tile,
    String? emptySubtitle,
  }) {
    final rows = page is AsyncData<List<T>> ? page.value : null;
    return Column(
      children: [
        Expanded(
          child: AsyncStateView<List<T>>(
            isLoading: page.isLoading,
            data: rows,
            errorMessage: page.hasError ? 'Could not load this page.' : null,
            onRetry: retry,
            isEmpty: (items) => items.isEmpty,
            emptyTitle: emptyTitle,
            emptySubtitle:
                emptySubtitle ??
                (_offset == 0
                    ? 'Refresh to check for new items.'
                    : 'Go back to the previous page.'),
            emptyActionLabel: 'Refresh',
            onEmptyAction: retry,
            builder: (context, items) => RefreshIndicator(
              onRefresh: () async => retry(),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, index) => tile(items[index]),
              ),
            ),
          ),
        ),
        if (_offset > 0 || rows?.length == _pageSize)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              TextButton(
                onPressed: _offset > 0
                    ? () => setState(() => _offset -= _pageSize)
                    : null,
                child: const Text('Previous'),
              ),
              TextButton(
                onPressed: rows?.length == _pageSize
                    ? () => setState(() => _offset += _pageSize)
                    : null,
                child: const Text('Next'),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _editJob([String? jobId]) async {
    final repository = ref.read(connectedJobsRepositoryProvider).value;
    if (repository == null || !_canManageJobs) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => JobEditorScreen(
          jobId: jobId,
          repository: repository,
          session: widget.session,
          onSaved: () => Navigator.of(context).pop(true),
        ),
      ),
    );
    if (mounted) ref.invalidate(connectedJobsPageProvider(_offset));
  }

  Future<void> _openJob(Job job) async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(job.title),
        content: SingleChildScrollView(
          child: Text(
            [
              job.description,
              if (job.instructions case final instructions?
                  when instructions.isNotEmpty)
                instructions,
              'Deadline · ${MaterialLocalizations.of(context).formatMediumDate(job.applicationDeadlineUtc.toLocal())}',
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
          if (job.status != JobStatus.draft)
            TextButton(
              onPressed: () => Navigator.pop(context, 'applicants'),
              child: const Text('Applicants'),
            ),
          if (_canManageJobs && job.status == JobStatus.draft)
            FilledButton(
              onPressed: () => Navigator.pop(context, 'edit'),
              child: const Text('Edit draft'),
            ),
          if (_canManageJobs && job.status == JobStatus.published)
            OutlinedButton(
              onPressed: () => Navigator.pop(context, 'close'),
              child: const Text('Close job'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'applicants':
        await _openApplicants(job);
      case 'edit':
        await _editJob(job.jobId);
      case 'close':
        await _confirmClose(job);
    }
  }

  Future<void> _openApplicants(Job job) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          JobApplicantsScreen(job: job, canManageExams: _canManageJobs),
    ),
  );

  Future<void> _confirmClose(Job job) async {
    final repository = ref.read(connectedJobsRepositoryProvider).value;
    if (repository == null) return;
    final request = ref.read(idGeneratorProvider).nextRequestId();
    var pending = false;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Close this job?'),
          content: Text(
            error ?? 'Closing stops new applications for ${job.title}.',
          ),
          actions: [
            TextButton(
              onPressed: pending ? null : () => Navigator.pop(context),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: pending
                  ? null
                  : () async {
                      update(() => pending = true);
                      final result = await repository.closeJob(
                        widget.session,
                        job.jobId,
                        expectedVersion: job.version,
                        requestId: request,
                      );
                      if (!context.mounted) return;
                      switch (result) {
                        case Success<Job>():
                          Navigator.pop(context);
                        case Failure<Job>(:final failure):
                          update(() {
                            error = failure.message;
                            pending = false;
                          });
                      }
                    },
              child: Text(pending ? 'Closing…' : 'Close job'),
            ),
          ],
        ),
      ),
    );
    if (mounted) ref.invalidate(connectedJobsPageProvider(_offset));
  }

  Future<void> _markRead(InboxEntry item) async {
    final repository = ref.read(connectedRecruitmentReadsProvider).value;
    if (repository == null) return;
    try {
      await repository.markRead(item.id, ref.read(clockProvider).nowUtc());
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not mark the message as read.')),
        );
      }
    } finally {
      if (mounted) ref.invalidate(connectedInboxPageProvider(_offset));
    }
  }

  String _label(String value) {
    final separated = value.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (match) => '${match[1]} ${match[2]}',
    );
    if (value.startsWith('hr')) return 'HR ${separated.substring(3)}';
    return '${separated[0].toUpperCase()}${separated.substring(1)}';
  }
}
