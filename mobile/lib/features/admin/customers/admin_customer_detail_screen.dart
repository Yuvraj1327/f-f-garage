import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/content_width.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/models/enums.dart';
import '../providers/admin_providers.dart';

/// One customer: contact details, account state, what they have booked and
/// spent (successful payments minus refunds), and their latest bookings.
class AdminCustomerDetailScreen extends ConsumerWidget {
  const AdminCustomerDetailScreen({super.key, required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(adminCustomerProvider(customerId));
    return Scaffold(
      appBar: AppBar(title: const Text('Customer')),
      body: SafeArea(
        child: AsyncView<AdminCustomerDetail>(
          value: detail,
          loading: const ListSkeleton(),
          onRetry: () => ref.invalidate(adminCustomerProvider(customerId)),
          builder: (data) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(adminCustomerProvider(customerId));
              await ref.read(adminCustomerProvider(customerId).future);
            },
            child: ContentWidth(
              child: ListView(
                key: const ValueKey('customer-detail'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  _Summary(customer: data.customer),
                  const SizedBox(height: 16),
                  _Bookings(detail: data),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.customer});

  final AdminCustomer customer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: CircleAvatar(
                    radius: 28,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Text(
                      customer.displayName.substring(0, 1).toUpperCase(),
                      style: textTheme.titleLarge,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(customer.displayName,
                          key: const ValueKey('customer-name'),
                          style: textTheme.titleLarge),
                      const SizedBox(height: 4),
                      StatusBadge(
                        label: customer.isActive ? 'Active' : 'Disabled',
                        tone: customer.isActive
                            ? BadgeTone.success
                            : BadgeTone.danger,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Line('Email', customer.email, 'email'),
            _Line('Mobile', customer.phone, 'phone'),
            _Line('Customer since', formatDate(customer.createdAt.toLocal()),
                'since'),
            _Line(
              'Last booking',
              customer.lastBookingAt == null
                  ? 'Never'
                  : formatDateTime(customer.lastBookingAt!),
              'last',
            ),
            const Divider(height: 24),
            Row(
              children: [
                _Figure('Bookings', '${customer.bookingsCount}', 'bookings'),
                _Figure('Completed', '${customer.completedCount}', 'completed'),
                _Figure('Spent', formatMoney(customer.totalSpent), 'spent'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Spent is successful payments minus recorded refunds.',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, this.keyName);

  final String label;
  final String? value;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
              width: 120, child: Text(label, style: textTheme.labelMedium)),
          Expanded(
            child: Text(
              (value == null || value!.isEmpty) ? '-' : value!,
              key: ValueKey('customer-$keyName'),
              style: textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.keyName);

  final String label;
  final String value;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(value,
              key: ValueKey('customer-figure-$keyName'),
              style: textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(label, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

BadgeTone _tone(BookingStatus status) {
  switch (status) {
    case BookingStatus.completed:
      return BadgeTone.success;
    case BookingStatus.cancelled:
      return BadgeTone.danger;
    case BookingStatus.pendingPayment:
      return BadgeTone.warning;
    case BookingStatus.confirmed:
    case BookingStatus.assigned:
    case BookingStatus.onTheWay:
    case BookingStatus.inProgress:
      return BadgeTone.info;
  }
}

String _statusLabel(BookingStatus status) {
  final words = status.apiValue.split('_');
  return [
    for (final w in words) '${w[0].toUpperCase()}${w.substring(1)}',
  ].join(' ');
}

class _Bookings extends StatelessWidget {
  const _Bookings({required this.detail});

  final AdminCustomerDetail detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final shown = detail.recentBookings.length;
    final total = detail.customer.bookingsCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Bookings', style: textTheme.titleMedium),
        const SizedBox(height: 8),
        if (detail.recentBookings.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'This customer has not booked anything yet.',
                key: const ValueKey('customer-no-bookings'),
                style: textTheme.bodyMedium,
              ),
            ),
          )
        else ...[
          for (final b in detail.recentBookings)
            Card(
              key: ValueKey('customer-booking-${b.id}'),
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(AppRoutes.adminBooking(b.id)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${b.bookingCode}  ·  ${b.serviceName}',
                                style: textTheme.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              '${b.packageName}  ·  ${formatDate(b.scheduledDate)}  ·  '
                              '${formatMoney(b.totalAmount)}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                          label: _statusLabel(b.status), tone: _tone(b.status)),
                    ],
                  ),
                ),
              ),
            ),
          if (total > shown)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Showing the latest $shown of $total bookings.',
                key: const ValueKey('customer-bookings-note'),
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}
