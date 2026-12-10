import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/preferences/app_preferences.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';
import '../providers/admin_providers.dart';

/// The administrator's own feed: bookings that were paid and need a driver, paid
/// bookings that were cancelled, payments that need a person to look at them,
/// and new reviews. Opening one marks it read and goes to its booking.
class AdminNotificationsScreen extends ConsumerStatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  ConsumerState<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState
    extends ConsumerState<AdminNotificationsScreen> {
  final _controller = PagedListController<AppNotification>();
  bool _unreadOnly = false;
  bool _markingAll = false;

  Future<void> _open(AppNotification item) async {
    if (!item.isRead) {
      _controller.update((n) => n.id == item.id, (n) => n.asRead());
      try {
        await ref.read(adminNotificationRepositoryProvider).markRead([item.id]);
        ref.invalidate(adminUnreadCountProvider);
      } catch (_) {
        // Not marked on the server: show the truth.
        if (mounted) await _controller.reload();
      }
    }
    if (!mounted || item.bookingId == null) return;
    await context.push(AppRoutes.adminBooking(item.bookingId!));
  }

  Future<void> _markAll() async {
    if (_markingAll) return;
    setState(() => _markingAll = true);
    try {
      await ref.read(adminNotificationRepositoryProvider).markRead();
      ref.invalidate(adminUnreadCountProvider);
      if (!mounted) return;
      await _controller.reload();
      if (mounted) showSnack(context, 'All notifications marked as read');
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(adminUnreadCountProvider).valueOrNull ?? 0;
    return AdminScaffold(
      section: AdminSection.notifications,
      actions: [
        TextButton(
          key: const ValueKey('mark-all-read'),
          onPressed: unread > 0 && !_markingAll ? _markAll : null,
          child: const Text('Mark all read'),
        ),
      ],
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('notifications-all'),
                      label: const Text('All'),
                      selected: !_unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = false),
                    ),
                    ChoiceChip(
                      key: const ValueKey('notifications-unread'),
                      label: Text(unread > 0 ? 'Unread ($unread)' : 'Unread'),
                      selected: _unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = true),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PagedList<AppNotification>(
                controller: _controller,
                resetKey: _unreadOnly,
                pageSize: 20,
                emptyIcon: Icons.notifications_none,
                emptyMessage: _unreadOnly
                    ? 'Nothing unread.'
                    : 'No notifications yet.\nNew paid bookings, payments to '
                        'review and new reviews appear here.',
                loadMoreKey: const ValueKey('notifications-load-more'),
                fetch: (offset, limit) async {
                  final page =
                      await ref.read(adminNotificationRepositoryProvider).list(
                            unreadOnly: _unreadOnly,
                            limit: limit,
                            offset: offset,
                          );
                  return PagedResult(
                    items: page.items,
                    total: page.total,
                    extra: page.unread,
                  );
                },
                itemBuilder: (context, item) => _Tile(item: item, onTap: _open),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _iconFor(String kind) {
  switch (kind) {
    case 'admin_booking_paid':
      return Icons.event_available_outlined;
    case 'admin_booking_cancelled':
      return Icons.cancel_outlined;
    case 'admin_payment_review':
      return Icons.flag_outlined;
    case 'admin_review_received':
      return Icons.star_outline;
    default:
      return Icons.notifications_outlined;
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.onTap});

  final AppNotification item;
  final Future<void> Function(AppNotification item) onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: ValueKey('notification-${item.id}'),
        leading: Icon(_iconFor(item.kind)),
        title: Text(
          item.title,
          style: item.isRead
              ? null
              : textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.body),
            Text(formatDateTime(item.createdAt), style: textTheme.bodySmall),
          ],
        ),
        isThreeLine: true,
        trailing: item.isRead
            ? null
            : Icon(
                Icons.circle,
                key: ValueKey('unread-dot-${item.id}'),
                size: 10,
                color: Theme.of(context).colorScheme.primary,
              ),
        onTap: () => onTap(item),
      ),
    );
  }
}

/// The bell in the admin app bar, with the number of unread notifications.
class AdminNotificationBell extends ConsumerWidget {
  const AdminNotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(adminUnreadCountProvider).valueOrNull ?? 0;
    // Settings > Notifications > "Unread badge" applies here too.
    final showBadge =
        ref.watch(notificationPrefsProvider.select((p) => p.showBadge));
    return IconButton(
      key: const ValueKey('admin-notifications-bell'),
      tooltip: unread > 0 ? 'Notifications ($unread unread)' : 'Notifications',
      icon: Badge(
        isLabelVisible: showBadge && unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => context.go(AppRoutes.adminNotifications),
    );
  }
}
