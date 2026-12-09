import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../applications/presentation/candidate_applications_screen.dart';
import '../../auth/application/session_controller.dart';

/// S04 Candidate Home dashboard with clear next action, applications, exams, and inbox.
class CandidateHomeScreen extends ConsumerStatefulWidget {
  const CandidateHomeScreen({super.key});

  @override
  ConsumerState<CandidateHomeScreen> createState() =>
      _CandidateHomeScreenState();
}

class _CandidateHomeScreenState extends ConsumerState<CandidateHomeScreen> {
  bool _loading = true;
  String? _error;
  List<Application> _apps = const <Application>[];
  List<ExamInvitation> _invitations = const <ExamInvitation>[];
  List<InterviewInvitation> _interviews = const <InterviewInvitation>[];
  int _unreadCount = 0;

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
    final appsRes = await ref
        .read(recruitmentRepositoryProvider)
        .listApplications(session);
    final invsRes = await ref
        .read(assessmentRepositoryProvider)
        .listInvitations(session);
    final itvsRes = await ref
        .read(interviewRepositoryProvider)
        .listInterviews(session);
    final notsRes = await ref
        .read(notificationRepositoryProvider)
        .listNotifications(session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (appsRes is Failure<List<Application>>) {
        _error = appsRes.failure.message;
        return;
      }
      _apps = appsRes.valueOrNull ?? const <Application>[];
      _invitations = invsRes.valueOrNull ?? const <ExamInvitation>[];
      _interviews = itvsRes.valueOrNull ?? const <InterviewInvitation>[];
      _unreadCount = (notsRes.valueOrNull ?? const <AppNotification>[])
          .where((n) => !n.isRead)
          .length;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final session = ref.watch(sessionControllerProvider).session;
    final theme = Theme.of(context);

    final activeInvs = _invitations
        .where(
          (i) =>
              i.status == InvitationStatus.issued ||
              i.status == InvitationStatus.active,
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Candidate Home'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: _unreadCount > 0,
              label: Text('$_unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: AsyncStateView<List<Application>>(
        isLoading: _loading,
        data: _apps,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, apps) => RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              Text(
                'Hello, ${session?.displayName ?? 'Candidate'}',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (activeInvs.isNotEmpty) ...<Widget>[
                InfoBanner(
                  title: 'Assessment Invitation Pending',
                  message:
                      'Complete your timed assessment before '
                      '${activeInvs.first.closesAtUtc.toLocal().toString().substring(0, 16)}.',
                  tone: StatusTone.info,
                  actionLabel: 'Open Instructions',
                  onAction: () => context.push(
                    '/exam/${activeInvs.first.invitationId}/instructions',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (_interviews.isNotEmpty) ...<Widget>[
                InfoBanner(
                  title: 'Upcoming Interview',
                  message:
                      'Scheduled for ${_interviews.first.scheduledAtUtc.toLocal().toString().substring(0, 16)} • ${_interviews.first.locationOrLink}',
                  tone: StatusTone.success,
                  actionLabel: 'View Details',
                  onAction: () => context.push(
                    '/candidate/applications/${_interviews.first.applicationId}',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (apps.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Start your first application',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Text(
                          'Browse open roles or paste a demo invitation link from HR.',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppPrimaryButton(
                          label: 'Explore Open Jobs',
                          onPressed: () => context.go('/candidate/jobs'),
                        ),
                      ],
                    ),
                  ),
                )
              else ...<Widget>[
                Text(
                  'Recent Applications (${apps.length})',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                ...apps
                    .take(4)
                    .map(
                      (app) => Card(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: ListTile(
                          title: Text('Application ${app.applicationId}'),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: StatusChip(
                              label: app.status.name,
                              tone: statusToneForApplication(app.status),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(
                            '/candidate/applications/${app.applicationId}',
                          ),
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
