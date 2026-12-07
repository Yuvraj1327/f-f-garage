import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/experience.dart';
import '../../payment/presentation/payment_widgets.dart';
import '../providers/experience_providers.dart';

/// Every payment the customer has made, newest first, and the invoices for the
/// bookings they paid for. [initialInvoices] opens the Invoices view.
class PaymentHistoryScreen extends ConsumerStatefulWidget {
  const PaymentHistoryScreen({super.key, this.initialInvoices = false});

  final bool initialInvoices;

  @override
  ConsumerState<PaymentHistoryScreen> createState() =>
      _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends ConsumerState<PaymentHistoryScreen> {
  late bool _invoices = widget.initialInvoices;

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(paymentHistoryProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(_invoices ? 'Digital invoices' : 'Payment history'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                children: [
                  FilterPill(
                    key: const ValueKey('view-payments'),
                    label: 'Payments',
                    selected: !_invoices,
                    onSelected: () => setState(() => _invoices = false),
                  ),
                  const SizedBox(width: 8),
                  FilterPill(
                    key: const ValueKey('view-invoices'),
                    label: 'Invoices',
                    selected: _invoices,
                    onSelected: () => setState(() => _invoices = true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: AsyncView<List<PaymentHistoryItem>>(
                value: history,
                loading: const ListSkeleton(count: 4),
                onRetry: () => ref.invalidate(paymentHistoryProvider),
                builder: (items) => RefreshIndicator(
                  onRefresh: () => ref.refresh(paymentHistoryProvider.future),
                  child: _invoices
                      ? _Invoices(items: items)
                      : _Payments(items: items),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

BadgeTone _tone(PaymentStatus status) {
  switch (status) {
    case PaymentStatus.successful:
      return BadgeTone.success;
    case PaymentStatus.failed:
      return BadgeTone.danger;
    case PaymentStatus.cancelled:
      return BadgeTone.neutral;
    case PaymentStatus.pending:
      return BadgeTone.warning;
  }
}

class _Payments extends StatelessWidget {
  const _Payments({required this.items});

  final List<PaymentHistoryItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 80),
          EmptyView(
            icon: Icons.account_balance_wallet_outlined,
            message: 'No payments yet.\nYour payments will show up here.',
          ),
        ],
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final p = items[index];
        return Card(
          key: ValueKey('payment-${p.id}'),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(AppRoutes.booking(p.bookingId)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${p.bookingCode} · ${p.isAdvance ? 'Advance' : 'Balance'}',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      Text(formatMoney(p.amount), style: textTheme.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(p.serviceName, style: textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      StatusBadge(
                        label: paymentStateWord(p.status),
                        tone: _tone(p.status),
                      ),
                      Text(formatDateTime(p.date), style: textTheme.bodySmall),
                      if (p.method != null && p.method!.isNotEmpty)
                        Text(methodLabel(p.method!), style: textTheme.bodySmall),
                    ],
                  ),
                  if (p.transactionId != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: SelectableText(
                        'Transaction ${p.transactionId}',
                        style: textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One invoice per booking that has at least one successful payment.
class _Invoices extends StatelessWidget {
  const _Invoices({required this.items});

  final List<PaymentHistoryItem> items;

  @override
  Widget build(BuildContext context) {
    final paid = <String, List<PaymentHistoryItem>>{};
    for (final p in items.where((p) => p.status == PaymentStatus.successful)) {
      paid.putIfAbsent(p.bookingId, () => []).add(p);
    }
    if (paid.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 80),
          EmptyView(
            icon: Icons.receipt_long_outlined,
            message: 'No invoices yet.\nAn invoice appears once you have paid '
                'for a booking.',
          ),
        ],
      );
    }
    final textTheme = Theme.of(context).textTheme;
    final entries = paid.entries.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final bookingPayments = entries[index].value;
        final first = bookingPayments.first;
        final total = bookingPayments.fold<double>(0, (a, p) => a + p.amount);
        return Card(
          key: ValueKey('invoice-${first.bookingId}'),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: Text('Invoice ${first.bookingCode}'),
            subtitle: Text('${first.serviceName}\nPaid ${formatMoney(total)}'),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right),
            titleTextStyle: textTheme.titleMedium,
            onTap: () => context.push(AppRoutes.bookingInvoice(first.bookingId)),
          ),
        );
      },
    );
  }
}
