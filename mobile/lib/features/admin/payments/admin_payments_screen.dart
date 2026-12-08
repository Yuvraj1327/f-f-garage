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
import '../../../data/models/payment.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';

/// Which payments the list shows. `null` status with [needsReview] false is "All".
enum _PaymentFilter {
  all('All', null, false),
  successful('Successful', PaymentStatus.successful, false),
  pending('Pending', PaymentStatus.pending, false),
  failed('Failed', PaymentStatus.failed, false),
  cancelled('Cancelled', PaymentStatus.cancelled, false),
  review('Needs review', null, true);

  const _PaymentFilter(this.label, this.status, this.needsReview);

  final String label;
  final PaymentStatus? status;
  final bool needsReview;
}

const int _pageSize = 25;

/// Every payment customers made, newest first, from `GET /admin/payments`.
/// Read-only: tapping a payment opens its booking, where refunds are recorded.
class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends ConsumerState<AdminPaymentsScreen> {
  _PaymentFilter _filter = _PaymentFilter.all;
  final List<AdminPayment> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  /// Ignores the answer of a request that a newer filter has replaced.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    final generation = ++_generation;
    setState(() {
      _error = null;
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _items.clear();
      }
    });
    try {
      final page = await ref.read(paymentRepositoryProvider).adminList(
            status: _filter.status,
            needsReview: _filter.needsReview ? true : null,
            limit: _pageSize,
            offset: more ? _items.length : 0,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _select(_PaymentFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      section: AdminSection.payments,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 56,
              child: ListView(
                key: const ValueKey('payment-filters'),
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  for (final f in _PaymentFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        key: ValueKey('payment-filter-${f.name}'),
                        label: f.label,
                        selected: f == _filter,
                        onSelected: () => _select(f),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _body(context)),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const ListSkeleton();
    if (_error != null && _items.isEmpty) {
      return ErrorView(message: errorMessage(_error!), onRetry: _load);
    }
    if (_items.isEmpty) {
      return EmptyView(
        icon: Icons.account_balance_wallet_outlined,
        message: _filter == _PaymentFilter.all
            ? 'No payments yet. They appear when customers pay for bookings.'
            : 'No ${_filter.label.toLowerCase()} payments.',
      );
    }
    final canLoadMore = _items.length < _total;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$_total payment${_total == 1 ? '' : 's'}',
              key: const ValueKey('payments-total'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          for (final item in _items) _PaymentCard(item: item),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(errorMessage(_error!),
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (canLoadMore)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                key: const ValueKey('payments-load-more'),
                onPressed: _loadingMore ? null : () => _load(more: true),
                child: Text(_loadingMore ? 'Loading...' : 'Load more'),
              ),
            ),
        ],
      ),
    );
  }
}

BadgeTone _tone(PaymentStatus status) {
  switch (status) {
    case PaymentStatus.successful:
      return BadgeTone.success;
    case PaymentStatus.pending:
      return BadgeTone.warning;
    case PaymentStatus.failed:
      return BadgeTone.danger;
    case PaymentStatus.cancelled:
      return BadgeTone.neutral;
  }
}

String _statusLabel(PaymentStatus status) =>
    '${status.apiValue[0].toUpperCase()}${status.apiValue.substring(1)}';

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.item});

  final AdminPayment item;

  @override
  Widget build(BuildContext context) {
    final p = item.payment;
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final when = p.paidAt ?? p.createdAt;
    return Card(
      key: ValueKey('payment-${p.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: p.bookingId == null
            ? null
            : () => context.push(AppRoutes.adminBooking(p.bookingId!)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(formatMoney(p.amount),
                        style: textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)),
                  ),
                  StatusBadge(
                      label: _statusLabel(p.status), tone: _tone(p.status)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [
                  p.kind.label,
                  if (p.method != null) p.method!.toUpperCase(),
                  formatDateTime(when.toLocal()),
                ].join(' - '),
                style: textTheme.bodySmall,
              ),
              if (p.transactionId != null) ...[
                const SizedBox(height: 2),
                Text('Ref ${p.transactionId}',
                    style: textTheme.labelSmall,
                    overflow: TextOverflow.ellipsis),
              ],
              if (!p.livemode) ...[
                const SizedBox(height: 2),
                Text('Test payment', style: textTheme.labelSmall),
              ],
              if (p.failureReason != null) ...[
                const SizedBox(height: 4),
                Text(p.failureReason!,
                    style: textTheme.bodySmall?.copyWith(color: scheme.error)),
              ],
              if (item.needsReview) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 16, color: scheme.tertiary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.reviewReason ?? 'Needs review',
                        style: textTheme.bodySmall
                            ?.copyWith(color: scheme.tertiary),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
