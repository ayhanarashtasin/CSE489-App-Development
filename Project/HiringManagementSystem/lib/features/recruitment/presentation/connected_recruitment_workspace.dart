import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/estely_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../hiring/presentation/form_link_tile.dart';
import '../../hiring/presentation/job_applicants_screen.dart';
import '../../jobs/data/connected_jobs_repository.dart';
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
  String _jobQuery = '';
  JobStatus? _jobStatusFilter;

  bool get _isHr => widget.session.role.isHr;
  bool get _canManageJobs => widget.session.role == UserRole.hrManager;

  @override
  Widget build(BuildContext context) {
    final canLoadJobs = ref.watch(connectedJobsRepositoryProvider).hasValue;
    final inboxAsync = ref.watch(connectedInboxPageProvider(0));
    final hasUnread =
        inboxAsync.asData?.value.any((item) => !item.isRead) ?? false;

    final headerTitle = switch (_section) {
      0 => _isHr ? 'Recruitment jobs' : 'Open jobs',
      1 => 'Create link',
      2 => _isHr ? 'Applicant queue' : 'My applications',
      3 => 'Inbox',
      _ => 'Account',
    };

    final headerSubtitle = switch (_section) {
      0 => widget.session.organizationName ?? 'GradGate workspace',
      1 => 'Build forms & share public links',
      2 => _isHr ? 'Review CVs & invite to exams' : 'Track your progress',
      3 => 'Updates & notifications',
      _ => widget.session.email,
    };

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            EstelyTabHeader(
              title: headerTitle,
              subtitle: headerSubtitle,
              leadingIcon: switch (_section) {
                0 => Icons.work_outline_rounded,
                1 => Icons.add_link_rounded,
                2 => Icons.people_outline_rounded,
                3 => Icons.inbox_outlined,
                _ => Icons.person_outline_rounded,
              },
              actions: <Widget>[
                if (_section == 0 && _canManageJobs)
                  EstelyCircleIconButton(
                    icon: Icons.add_rounded,
                    tooltip: 'New job',
                    filled: true,
                    onPressed: canLoadJobs ? () => _editJob() : null,
                  ),
              ],
            ),
            Expanded(
              child: switch (_section) {
                0 => _jobList(),
                1 => _links(),
                2 => _applications(),
                3 => _inbox(),
                _ => _account(),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: EstelyFloatingNavBar(
        selectedIndex: _section,
        onSelected: (index) => setState(() {
          _section = index;
          _offset = 0;
        }),
        items: <EstelyNavItem>[
          const EstelyNavItem(
            icon: Icons.work_outline_rounded,
            selectedIcon: Icons.work_rounded,
            label: 'Jobs',
          ),
          const EstelyNavItem(
            icon: Icons.add_link_rounded,
            selectedIcon: Icons.link_rounded,
            label: 'Links',
          ),
          EstelyNavItem(
            icon: Icons.description_outlined,
            selectedIcon: Icons.description_rounded,
            label: _isHr ? 'Applicants' : 'Applications',
          ),
          EstelyNavItem(
            icon: Icons.inbox_outlined,
            selectedIcon: Icons.inbox_rounded,
            label: 'Inbox',
            showBadge: hasUnread,
          ),
          const EstelyNavItem(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Account',
          ),
        ],
      ),
    );
  }

  Widget _jobList() {
    final provider = connectedJobsPageProvider(_offset);
    final page = ref.watch(provider);
    final rows = page is AsyncData<List<Job>> ? page.value : null;
    final filtered = rows?.where((job) {
      if (_jobStatusFilter != null && job.status != _jobStatusFilter) {
        return false;
      }
      if (_jobQuery.isNotEmpty &&
          !job.title.toLowerCase().contains(_jobQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: <Widget>[
        if (rows != null && rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.space20,
              AppSpacing.xs,
              AppSpacing.space20,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  onChanged: (v) => setState(() => _jobQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search jobs',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.pillRadius,
                      ),
                      borderSide: BorderSide(color: context.estely.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.pillRadius,
                      ),
                      borderSide: BorderSide(color: context.estely.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.pillRadius,
                      ),
                      borderSide: BorderSide(
                        color: context.estely.brand,
                        width: 2,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: FilterChip(
                          label: const Text('All'),
                          selected: _jobStatusFilter == null,
                          onSelected: (_) =>
                              setState(() => _jobStatusFilter = null),
                        ),
                      ),
                      for (final status in JobStatus.values)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: FilterChip(
                            label: Text(_label(status.name)),
                            selected: _jobStatusFilter == status,
                            onSelected: (selected) => setState(
                              () => _jobStatusFilter = selected ? status : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: _page<Job>(
            page.whenData((_) => filtered ?? const <Job>[]),
            emptyTitle: rows != null && rows.isNotEmpty
                ? 'No jobs match this filter'
                : _isHr
                ? 'No assigned jobs on this page'
                : 'No open jobs on this page',
            emptySubtitle: rows != null && rows.isNotEmpty
                ? 'Clear the search or switch back to All.'
                : null,
            retry: () => ref.invalidate(provider),
            rawCount: rows?.length,
            tile: (job) => _jobCard(job),
          ),
        ),
      ],
    );
  }

  Widget _jobCard(Job job) {
    final theme = Theme.of(context);
    final estely = context.estely;
    final statusTone = switch (job.status) {
      JobStatus.published => StatusTone.success,
      JobStatus.draft => StatusTone.warning,
      JobStatus.closed => StatusTone.neutral,
    };
    return EstelyTap(
      onTap: () => _openJob(job),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: <Widget>[
              const EstelyIconBadge(icon: Icons.work_outline_rounded),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(job.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: <Widget>[
                        StatusChip(
                          label: _label(job.status.name),
                          tone: statusTone,
                        ),
                        StatusChip(
                          label: _label(job.category.name),
                          tone: StatusTone.neutral,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right_rounded, color: estely.muted),
            ],
          ),
        ),
      ),
    );
  }

  /// "Create link": one application form and public link per job.
  Widget _links() {
    final provider = connectedJobsPageProvider(_offset);
    return _page<Job>(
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
      return _page<Job>(
        ref.watch(jobs),
        emptyTitle: 'No jobs to review yet',
        retry: () => ref.invalidate(jobs),
        tile: (job) => EstelyTap(
          onTap: () => _openApplicants(job),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: <Widget>[
                  const EstelyIconBadge(icon: Icons.people_alt_outlined),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          job.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_label(job.status.name)} · review applicants',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: context.estely.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final provider = connectedApplicationsPageProvider(_offset);
    return _page(
      ref.watch(provider),
      emptyTitle: 'No applications on this page',
      retry: () => ref.invalidate(provider),
      tile: (item) => Card(
        child: ListTile(
          leading: const EstelyIconBadge(icon: Icons.description_outlined),
          title: Text(item.jobTitle),
          subtitle: Text(
            [
              _label(item.status.name),
              if (_isHr) item.id,
              ?item.clarification,
            ].join('\n'),
          ),
        ),
      ),
    );
  }

  Widget _inbox() {
    final provider = connectedInboxPageProvider(_offset);
    return _page<InboxEntry>(
      ref.watch(provider),
      emptyTitle: 'No messages on this page',
      retry: () => ref.invalidate(provider),
      tile: (item) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          leading: EstelyIconBadge(
            icon: item.isRead
                ? Icons.drafts_outlined
                : Icons.mark_email_unread_outlined,
          ),
          title: Text(item.title),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(item.message),
          ),
          trailing: item.isRead
              ? null
              : IconButton(
                  onPressed: () => _markRead(item),
                  icon: const Icon(Icons.mark_email_read_outlined),
                  tooltip: 'Mark as read',
                ),
        ),
      ),
    );
  }

  Widget _account() {
    final theme = Theme.of(context);
    final estely = context.estely;
    final themeMode = ref.watch(themeModeProvider);
    final roleLabel = _label(widget.session.role.name);
    final initials = _initials(
      widget.session.displayName.isNotEmpty
          ? widget.session.displayName
          : widget.session.email,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space20,
        AppSpacing.sm,
        AppSpacing.space20,
        112,
      ),
      children: <Widget>[
        // Estely Profile Hero Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.space20),
            child: Row(
              children: <Widget>[
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: estely.brand,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: estely.onBrand,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (widget.session.displayName != widget.session.email)
                        Text(
                          widget.session.displayName,
                          style: theme.textTheme.titleLarge,
                        ),
                      Text(
                        roleLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: estely.brand,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.session.email,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          'Appearance',
          style: theme.textTheme.labelLarge?.copyWith(color: estely.muted),
        ),
        const SizedBox(height: AppSpacing.sm),
        EstelySegmentedControl<ThemeMode>(
          selected: themeMode,
          onChanged: (mode) =>
              ref.read(themeModeProvider.notifier).setThemeMode(mode),
          options: const <({ThemeMode value, String label})>[
            (value: ThemeMode.system, label: 'System'),
            (value: ThemeMode.light, label: 'Light'),
            (value: ThemeMode.dark, label: 'Dark'),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        EstelyGroupedPanel(
          children: <Widget>[
            if (widget.session.organizationName case final name?)
              EstelySettingsRow(
                icon: Icons.business_outlined,
                title: 'Organization',
                subtitle: name,
              ),
            EstelySettingsRow(
              icon: Icons.verified_user_outlined,
              title: 'Access scope',
              subtitle: _canManageJobs
                  ? 'Manage jobs, forms, exams & invitations'
                  : 'Review assigned jobs & applicants',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        OutlinedButton.icon(
          onPressed: widget.onSignOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Sign out'),
        ),
      ],
    );
  }

  Widget _page<T>(
    AsyncValue<List<T>> page, {
    required String emptyTitle,
    required VoidCallback retry,
    required Widget Function(T) tile,
    String? emptySubtitle,
    int? rawCount,
  }) {
    final rows = page is AsyncData<List<T>> ? page.value : null;
    final pageCount = rawCount ?? rows?.length;
    return Column(
      children: <Widget>[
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
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.space20,
                  AppSpacing.xs,
                  AppSpacing.space20,
                  112,
                ),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) => tile(items[index]),
              ),
            ),
          ),
        ),
        if (_offset > 0 || pageCount == _pageSize)
          Padding(
            padding: const EdgeInsets.only(bottom: 92),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: <Widget>[
                TextButton(
                  onPressed: _offset > 0
                      ? () => setState(() => _offset -= _pageSize)
                      : null,
                  child: const Text('Previous'),
                ),
                TextButton(
                  onPressed: pageCount == _pageSize
                      ? () => setState(() => _offset += _pageSize)
                      : null,
                  child: const Text('Next'),
                ),
              ],
            ),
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
        actions: <Widget>[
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
          actions: <Widget>[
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

  static String _initials(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'[\s@._-]+'))
        .where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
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
