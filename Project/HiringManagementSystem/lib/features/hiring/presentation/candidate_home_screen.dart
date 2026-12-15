import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/estely_components.dart';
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
    final inboxAsync = ref.watch(connectedInboxPageProvider(0));
    final hasUnread =
        inboxAsync.asData?.value.any((item) => !item.isRead) ?? false;

    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            EstelyTabHeader(
              title: switch (_section) {
                0 => 'My exams',
                1 => 'Inbox',
                _ => 'Account',
              },
              subtitle: switch (_section) {
                0 => 'Invitations & released results',
                1 => 'Messages from hiring teams',
                _ => widget.session.email,
              },
              leadingIcon: switch (_section) {
                0 => Icons.quiz_outlined,
                1 => Icons.inbox_outlined,
                _ => Icons.person_outline_rounded,
              },
            ),
            Expanded(
              child: switch (_section) {
                0 => const MyExamsView(),
                1 => _inbox(),
                _ => _account(),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: EstelyFloatingNavBar(
        selectedIndex: _section,
        onSelected: (index) => setState(() => _section = index),
        items: <EstelyNavItem>[
          const EstelyNavItem(
            icon: Icons.quiz_outlined,
            selectedIcon: Icons.quiz_rounded,
            label: 'My exams',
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
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.space20,
            AppSpacing.xs,
            AppSpacing.space20,
            112,
          ),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) => Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              leading: EstelyIconBadge(
                icon: items[index].isRead
                    ? Icons.drafts_outlined
                    : Icons.mark_email_unread_outlined,
              ),
              title: Text(items[index].title),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(items[index].message),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _account() {
    final theme = Theme.of(context);
    final estely = context.estely;
    final themeMode = ref.watch(themeModeProvider);
    final parts = widget.session.displayName
        .trim()
        .split(RegExp(r'[\s@._-]+'))
        .where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space20,
        AppSpacing.sm,
        AppSpacing.space20,
        112,
      ),
      children: <Widget>[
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
                    initials.isEmpty ? 'C' : initials,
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
                      Text('Candidate', style: theme.textTheme.titleLarge),
                      if (widget.session.displayName != widget.session.email)
                        Text(
                          widget.session.displayName,
                          style: theme.textTheme.bodyLarge,
                        ),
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
        const EstelyGroupedPanel(
          children: <Widget>[
            EstelySettingsRow(
              icon: Icons.vpn_key_outlined,
              title: 'Temporary exam access',
              subtitle:
                  'Your exam login is temporary and works for 3 sign-ins. '
                  'Stay signed in on this device until you finish your exam.',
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
}
