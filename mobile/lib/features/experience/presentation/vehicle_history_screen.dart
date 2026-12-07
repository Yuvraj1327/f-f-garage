import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/experience.dart';
import '../../booking/presentation/booking_widgets.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import '../providers/experience_providers.dart';

/// Every booking made for one saved vehicle: when, what was done, the parts the
/// customer approved, what they paid, and a link to the invoice.
class VehicleHistoryScreen extends ConsumerWidget {
  const VehicleHistoryScreen({super.key, required this.vehicleId});

  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(vehicleHistoryProvider(vehicleId));
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? const [];
    final vehicle = vehicles.where((v) => v.id == vehicleId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(vehicle == null ? 'Service history' : vehicle.title),
      ),
      body: SafeArea(
        child: AsyncView<VehicleHistory>(
          value: history,
          loading: const ListSkeleton(count: 3),
          onRetry: () => ref.invalidate(vehicleHistoryProvider(vehicleId)),
          builder: (data) => RefreshIndicator(
            onRefresh: () => ref.refresh(vehicleHistoryProvider(vehicleId).future),
            child: data.items.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      EmptyView(
                        icon: Icons.history,
                        message: 'No services for this vehicle yet.',
                        action: FilledButton(
                          onPressed: () => context.push(AppRoutes.browseServices),
                          child: const Text('Book a service'),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      if (data.lastServiceDate != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Last serviced ${formatDate(data.lastServiceDate!)}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      for (final item in data.items) _HistoryCard(item: item),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});

  final VehicleHistoryItem item;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final when = item.completedAt ?? item.scheduledDate;
    return Card(
      key: ValueKey('history-${item.bookingId}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.booking(item.bookingId)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(item.serviceName, style: textTheme.titleMedium),
                  ),
                  StatusBadge(
                    label: bookingStatusLabel(item.status),
                    tone: bookingStatusTone(item.status),
                  ),
                ],
              ),
              Text('${item.packageName} · ${item.bookingCode}',
                  style: textTheme.bodySmall),
              const SizedBox(height: 6),
              Text(formatDate(when), style: textTheme.bodyMedium),
              if (item.partsReplaced.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Parts replaced', style: textTheme.labelMedium),
                for (final p in item.partsReplaced)
                  Text('• ${p.name} (${formatMoney(p.amount)})',
                      style: textTheme.bodyMedium),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Paid ${formatMoney(item.amountPaid)} of '
                      '${formatMoney(item.totalAmount)}',
                      style: textTheme.bodyMedium,
                    ),
                  ),
                  if (item.amountPaid > 0)
                    TextButton.icon(
                      key: ValueKey('history-invoice-${item.bookingId}'),
                      onPressed: () => context
                          .push(AppRoutes.bookingInvoice(item.bookingId)),
                      icon: const Icon(Icons.receipt_long_outlined, size: 18),
                      label: const Text('Invoice'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
