import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/billing.dart';
import '../../../data/models/booking.dart';
import '../../booking/presentation/booking_widgets.dart';
import '../../booking/providers/booking_providers.dart';
import '../../payment/presentation/payment_widgets.dart';
import '../../support/providers/support_providers.dart';

/// The digital invoice of one booking: what was done, what it cost, what was
/// paid and what is left. All figures come from the server's bill; nothing is
/// calculated on the phone. "Copy invoice" puts a plain-text copy on the
/// clipboard to paste into a message or email.
class InvoiceScreen extends ConsumerWidget {
  const InvoiceScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final booking = ref.watch(bookingProvider(bookingId));
    final bill = ref.watch(billProvider(bookingId));
    final garage = ref.watch(supportContactProvider).valueOrNull?.name ?? '';
    final both = (booking.hasValue && bill.hasValue)
        ? (booking.requireValue, bill.requireValue)
        : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Invoice'),
        actions: [
          if (both != null)
            IconButton(
              key: const ValueKey('copy-invoice'),
              tooltip: 'Copy invoice',
              icon: const Icon(Icons.copy_outlined),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: _plainText(garage, both.$1, both.$2)),
                );
                if (context.mounted) {
                  showSuccessSnack(context, 'Invoice copied to clipboard');
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: AsyncView<(Booking, Bill)>(
          value: booking.isLoading || bill.isLoading
              ? const AsyncLoading()
              : booking.hasError
                  ? AsyncError(booking.error!, booking.stackTrace!)
                  : bill.hasError
                      ? AsyncError(bill.error!, bill.stackTrace!)
                      : AsyncData((booking.requireValue, bill.requireValue)),
          loading: const ListSkeleton(count: 3),
          onRetry: () {
            ref.invalidate(bookingProvider(bookingId));
            ref.invalidate(billProvider(bookingId));
          },
          builder: (data) => _Invoice(
            garage: garage,
            booking: data.$1,
            bill: data.$2,
          ),
        ),
      ),
    );
  }

  static String _plainText(String garage, Booking booking, Bill bill) {
    final b = StringBuffer()
      ..writeln(garage.isEmpty ? 'Invoice' : '$garage - Invoice')
      ..writeln('Booking: ${bill.bookingCode}')
      ..writeln('Date: ${formatDate(booking.date)}')
      ..writeln('Customer: ${booking.customerName}');
    if (booking.vehicleLine != null) b.writeln('Vehicle: ${booking.vehicleLine}');
    b
      ..writeln('Service: ${bill.serviceName} - ${bill.packageName}')
      ..writeln()
      ..writeln('${bill.packageName}: ${formatMoney(bill.packagePrice)}');
    if (bill.addonsTotal > 0) {
      b.writeln('Add-ons: ${formatMoney(bill.addonsTotal)}');
    }
    for (final e in bill.approvedExtras) {
      b.writeln('${e.name}: ${formatMoney(e.amount)}');
    }
    if (bill.discountAmount > 0) {
      b.writeln('Coupon ${bill.couponCode ?? ''}: -${formatMoney(bill.discountAmount)}');
    }
    b
      ..writeln('Total: ${formatMoney(bill.finalTotal)}')
      ..writeln();
    for (final p in bill.successfulPayments) {
      b.writeln('Paid (${p.kind.label}) ${formatMoney(p.amount)}'
          '${p.transactionId == null ? '' : ' - ${p.transactionId}'}');
    }
    b.writeln('Balance due: ${formatMoney(bill.balanceDue)}');
    return b.toString();
  }
}

class _Invoice extends StatelessWidget {
  const _Invoice({
    required this.garage,
    required this.booking,
    required this.bill,
  });

  final String garage;
  final Booking booking;
  final Bill bill;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionCard(
          title: garage.isEmpty ? 'Invoice' : garage,
          children: [
            SummaryRow(label: 'Booking', value: bill.bookingCode),
            SummaryRow(label: 'Service date', value: formatDate(booking.date)),
            SummaryRow(label: 'Customer', value: booking.customerName),
            if (booking.vehicleLine != null)
              SummaryRow(label: 'Vehicle', value: booking.vehicleLine!),
            SummaryRow(
              label: 'Status',
              value: bill.isFinal ? 'Final bill' : 'Bill so far',
            ),
          ],
        ),
        SectionCard(
          title: bill.serviceName,
          children: [
            SummaryRow(
              label: bill.packageName,
              value: formatMoney(bill.packagePrice),
            ),
            if (bill.addonsTotal > 0)
              SummaryRow(
                label: 'Add-ons',
                value: formatMoney(bill.addonsTotal),
              ),
            for (final e in bill.approvedExtras)
              SummaryRow(
                label: '${e.name} (${chargeTypeLabel(e.chargeType)}, approved)',
                value: formatMoney(e.amount),
              ),
            if (bill.discountAmount > 0)
              SummaryRow(
                label: 'Coupon ${bill.couponCode ?? ''}'.trim(),
                value: '- ${formatMoney(bill.discountAmount)}',
              ),
            const Divider(),
            SummaryRow(
              label: 'Total',
              value: formatMoney(bill.finalTotal),
              bold: true,
            ),
          ],
        ),
        SectionCard(
          title: 'Payments',
          children: [
            if (bill.successfulPayments.isEmpty)
              Text('Nothing paid yet.', style: textTheme.bodyMedium),
            for (final p in bill.successfulPayments) ...[
              SummaryRow(
                label: '${p.kind.label}'
                    '${p.paidAt == null ? '' : ' · ${formatDateTime(p.paidAt!)}'}',
                value: formatMoney(p.amount),
              ),
              if ((p.method ?? '').isNotEmpty || p.transactionId != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SelectableText(
                    [
                      if ((p.method ?? '').isNotEmpty) methodLabel(p.method!),
                      if (p.transactionId != null) p.transactionId!,
                    ].join(' · '),
                    style: textTheme.bodySmall,
                  ),
                ),
            ],
            for (final r in bill.refunds)
              SummaryRow(
                label: 'Refund · ${formatDate(r.createdAt)}',
                value: '- ${formatMoney(r.amount)}',
              ),
            const Divider(),
            SummaryRow(
              label: 'Balance due',
              value: formatMoney(bill.balanceDue),
              bold: true,
            ),
          ],
        ),
        Text(
          'Prices and payments are calculated by the garage\'s server.',
          style: textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
