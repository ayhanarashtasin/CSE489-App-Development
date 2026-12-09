import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../shared/domain/auth_models.dart';
import '../../recruitment/application/connected_recruitment_providers.dart';
import '../../recruitment/data/connected_recruitment_reads.dart';
import 'candidate_exams_screen.dart';

/// Home for candidate exam accounts created by HR invitations.
class CandidateHomeScreen extends ConsumerStatefulWidget {
  const CandidateHomeScreen({
    required this.session,
    required this.onSignOut,
    super.key,
  });

  final UserSession session;
  final VoidCallback onSignOut;

  @override
  ConsumerState<CandidateHomeScreen> createState() =>
      _CandidateHomeScreenState();
}

class _CandidateHomeScreenState extends ConsumerState<CandidateHomeScreen> {
  var _section = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_section) {
          0 => 'My exams',
          1 => 'Inbox',
          _ => 'Account',
        }),
      ),
      body: SafeArea(
        child: switch (_section) {
          0 => const MyExamsView(),
          1 => _inbox(),
          _ => _account(),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _section,
        onDestinationSelected: (index) => setState(() => _section = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.quiz_outlined),
            label: 'My exams',
          ),
          NavigationDestination(
            icon: Icon(Icons.inbox_outlined),
            label: 'Inbox',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Account',
          ),
        ],
      ),
    );
  }

  Widget _inbox() {
    final provider = connectedInboxPageProvider(0);
    final page = ref.watch(provider);
    return AsyncStateView<List<InboxEntry>>(
      isLoading: page.isLoading,
      data: page.asData?.value,
      errorMessage: page.hasError ? 'Could not load messages.' : null,
      onRetry: () => ref.invalidate(provider),
      isEmpty: (items) => items.isEmpty,
      emptyTitle: 'No messages',
      emptySubtitle: 'Updates about your exams appear here.',
      builder: (context, items) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(provider),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) => ListTile(
            leading: Icon(
              items[index].isRead
                  ? Icons.drafts_outlined
                  : Icons.mark_email_unread_outlined,
            ),
            title: Text(items[index].title),
            subtitle: Text(items[index].message),
          ),
        ),
      ),
    );
  }

  Widget _account() => ListView(
    padding: const EdgeInsets.all(AppSpacing.lg),
    children: [
      Text('Candidate', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: AppSpacing.sm),
      if (widget.session.displayName != widget.session.email)
        Text(widget.session.displayName),
      Text(widget.session.email),
      const SizedBox(height: AppSpacing.md),
      const Text(
        'Your exam login is temporary and works for 3 sign-ins. Stay signed '
        'in on this device until you finish your exam.',
      ),
      const SizedBox(height: AppSpacing.lg),
      OutlinedButton(
        onPressed: widget.onSignOut,
        child: const Text('Sign out'),
      ),
    ],
  );
}
