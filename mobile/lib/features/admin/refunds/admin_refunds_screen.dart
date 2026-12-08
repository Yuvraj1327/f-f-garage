import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';
import '../presentation/date_range_bar.dart';

/// Every refund an admin recorded, newest first, from `GET /admin/refunds`.
/// Each shows its booking, the payment it came out of and whether that payment
/// is now refunded in full. Refunds are recorded from a booking's bill, not here.
class AdminRefundsScreen extends ConsumerStatefulWidget {
  const AdminRefundsScreen({super.key});

  @override
  ConsumerState<AdminRefundsScreen> createState() => _AdminRefundsScreenState();
}

class _AdminRefundsScreenState extends ConsumerState<AdminRefundsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';

  /// Null = all time.
  DateTimeRange? _range;
  bool _filterByDate = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted && text.trim() != _query) {
        setState(() => _query = text.trim());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isNotEmpty || _filterByDate;
    return AdminScaffold(
      section: AdminSection.refunds,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                key: const ValueKey('refunds-search'),
                controller: _search,
                onChanged: _onSearch,
                decoration: const InputDecoration(
                  hintText: 'Customer, booking (FF-000123) or payment ID',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('refunds-all-time'),
                      label: const Text('All time'),
                      selected: !_filterByDate,
                      onSelected: (_) => setState(() => _filterByDate = false),
                    ),
                    ChoiceChip(
                      key: const ValueKey('refunds-pick-dates'),
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        _filterByDate && _range != null
                            ? '${formatDate(_range!.start)} - ${formatDate(_range!.end)}'
                            : 'Pick dates',
                      ),
                      selected: _filterByDate,
                      onSelected: (_) async {
                        final now = DateTime.now();
                        final today = DateTime(now.year, now.month, now.day);
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(today.year - 3),
                          lastDate: today,
                          initialDateRange:
                              _range ?? presetRange(RangePreset.last30),
                        );
                        if (picked != null && mounted) {
                          setState(() {
                            _range = picked;
                            _filterByDate = true;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PagedList<AdminRefund>(
                resetKey: (_query, _filterByDate ? _range : null),
                emptyIcon: Icons.assignment_return_outlined,
                emptyMessage: filtered
                    ? 'No refunds match.'
                    : 'No refunds recorded yet. A refund is recorded from a '
                        "booking's bill.",
                loadMoreKey: const ValueKey('refunds-load-more'),
                fetch: (offset, limit) async {
                  final range = _filterByDate ? _range : null;
                  final page =
                      await ref.read(adminManagementRepositoryProvider).refunds(
                            query: _query,
                            from: range?.start,
                            to: range?.end,
                            limit: limit,
                            offset: offset,
                          );
                  return PagedResult(
                    items: page.items,
                    total: page.total,
                    extra: page.totalAmount,
                  );
                },
                headerBuilder: (context, total, extra) => Text(
                  '$total refund${total == 1 ? '' : 's'}  ·  '
                  '${formatMoney((extra as double?) ?? 0)} refunded',
                  key: const ValueKey('refunds-total'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                itemBuilder: (context, refund) => _RefundCard(refund: refund),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefundCard extends StatelessWidget {
  const _RefundCard({required this.refund});

  final AdminRefund refund;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final payment = [
      'Paid ${formatMoney(refund.paymentAmount)}',
      if (refund.paymentMethod != null) refund.paymentMethod!.toUpperCase(),
    ].join(' · ');
    return Card(
      key: ValueKey('refund-${refund.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.adminBooking(refund.bookingId)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatMoney(refund.amount),
                      style: textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  StatusBadge(
                    label: refund.isFull ? 'Fully refunded' : 'Partly refunded',
                    tone: refund.isFull ? BadgeTone.neutral : BadgeTone.warning,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${refund.bookingCode}  ·  ${refund.customerName ?? 'Customer'}',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 2),
              Text(
                '$payment  ·  ${formatMoney(refund.refundedOnPayment)} refunded in all',
                style: textTheme.bodySmall,
              ),
              if (refund.paymentReference != null)
                Text('Ref ${refund.paymentReference}',
                    style: textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis),
              if (refund.note != null) ...[
                const SizedBox(height: 4),
                Text('Reason: ${refund.note}', style: textTheme.bodySmall),
              ],
              const SizedBox(height: 4),
              Text(
                '${formatDateTime(refund.createdAt)}'
                '${refund.recordedByName != null ? '  ·  by ${refund.recordedByName}' : ''}',
                style: textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
