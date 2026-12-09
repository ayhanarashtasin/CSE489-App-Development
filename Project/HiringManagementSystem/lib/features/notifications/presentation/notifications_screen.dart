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
import '../../auth/application/session_controller.dart';

/// S18 Notifications Inbox (scoped to signed-in user) + HR Simulated Email Outbox.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _loading = true;
  bool _showOutbox = false;
  String? _error;
  List<AppNotification> _inbox = const <AppNotification>[];
  List<AppNotification> _outbox = const <AppNotification>[];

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
    final repo = ref.read(notificationRepositoryProvider);
    final inboxRes = await repo.listNotifications(session);
    List<AppNotification> outbox = const <AppNotification>[];
    if (session.role.isHr) {
      final outRes = await repo.listSimulatedOutbox(session);
      if (outRes is Success<List<AppNotification>>) {
        outbox = outRes.value;
      }
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _outbox = outbox;
      if (inboxRes is Success<List<AppNotification>>) {
        _inbox = inboxRes.value;
      } else if (inboxRes is Failure<List<AppNotification>>) {
        _error = inboxRes.failure.message;
      }
    });
  }

  Future<void> _openNotification(AppNotification item) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    if (!_showOutbox && !item.isRead) {
      await ref
          .read(notificationRepositoryProvider)
          .markRead(session, item.notificationId);
      ref.read(dataRevisionProvider.notifier).bump();
      await _load();
    }
    if (!mounted) return;
    final route = item.actionRoute;
    if (!_showOutbox && route != null && route.startsWith('/')) {
      await context.push(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final isHr =
        ref.watch(sessionControllerProvider).session?.role.isHr ?? false;
    final items = _showOutbox ? _outbox : _inbox;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Column(
        children: <Widget>[
          if (isHr)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: SegmentedButton<bool>(
                segments: <ButtonSegment<bool>>[
                  ButtonSegment<bool>(
                    value: false,
                    label: Text('Inbox (${_inbox.length})'),
                  ),
                  ButtonSegment<bool>(
                    value: true,
                    label: Text('Simulated Email Outbox (${_outbox.length})'),
                  ),
                ],
                selected: <bool>{_showOutbox},
                onSelectionChanged: (s) =>
                    setState(() => _showOutbox = s.first),
              ),
            ),
          if (_showOutbox)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: InfoBanner(
                title: 'Simulated Outbox — No Real Emails Sent',
                message:
                    'Live outbound email delivery is deferred. These previews '
                    'record every candidate communication triggered by HR actions.',
                tone: StatusTone.info,
              ),
            ),
          Expanded(
            child: AsyncStateView<List<AppNotification>>(
              isLoading: _loading,
              data: items,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: _showOutbox
                  ? 'No simulated emails queued yet'
                  : 'No notifications yet',
              emptySubtitle: 'Updates appear here as applications progress.',
              builder: (context, list) => ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: list.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, idx) {
                  final item = list[idx];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(AppSpacing.md),
                      leading: Icon(
                        item.isRead
                            ? Icons.mark_email_read_outlined
                            : Icons.mark_email_unread_outlined,
                        color: item.isRead
                            ? Theme.of(context).colorScheme.onSurfaceVariant
                            : Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(
                        item.title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: item.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SizedBox(height: 4),
                          Text(item.message),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppSpacing.sm,
                            children: <Widget>[
                              StatusChip(
                                label: item.deliveryState.name,
                                tone: StatusTone.neutral,
                              ),
                              if (!item.isRead && !_showOutbox)
                                const StatusChip(
                                  label: 'Unread',
                                  tone: StatusTone.info,
                                ),
                            ],
                          ),
                        ],
                      ),
                      onTap: () => _openNotification(item),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
