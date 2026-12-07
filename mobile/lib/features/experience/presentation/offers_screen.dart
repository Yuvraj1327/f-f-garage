import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/experience.dart';
import '../../../data/providers/data_providers.dart';
import '../providers/experience_providers.dart';

/// Coupons the customer can use now, and the coupons already used on their
/// bookings. Codes are applied at checkout, where the server checks them and
/// works out the discount.
///
/// Reward points and referrals are not here: they need server-side rules the
/// backend does not have yet.
class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coupons = ref.watch(availableCouponsProvider);
    final used = ref.watch(_usedCouponsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Offers & coupons')),
      body: SafeArea(
        child: AsyncView<List<AvailableCoupon>>(
          value: coupons,
          loading: const ListSkeleton(count: 3),
          onRetry: () => ref.invalidate(availableCouponsProvider),
          builder: (items) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(_usedCouponsProvider);
              final fresh = ref.refresh(availableCouponsProvider.future);
              await fresh;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                const SectionHeader(title: 'Available coupons'),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: EmptyView(
                      icon: Icons.local_offer_outlined,
                      message: 'No coupons available right now.',
                    ),
                  ),
                for (final c in items) _CouponTile(coupon: c),
                used.maybeWhen(
                  data: (rows) => rows.isEmpty
                      ? const SizedBox.shrink()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeader(title: 'Coupons you used'),
                            for (final row in rows)
                              ListTile(
                                key: ValueKey('used-${row.bookingId}'),
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.check_circle_outline),
                                title: Text(row.code),
                                subtitle: Text(
                                  '${row.bookingCode} · saved '
                                  '${formatMoney(row.saved)}',
                                ),
                                onTap: () => context
                                    .push(AppRoutes.booking(row.bookingId)),
                              ),
                          ],
                        ),
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UsedCoupon {
  const _UsedCoupon(this.code, this.bookingId, this.bookingCode, this.saved);

  final String code;
  final String bookingId;
  final String bookingCode;
  final double saved;
}

/// The customer's own bookings that carried a coupon (cancelled ones excluded:
/// the server gives the coupon back when a booking is cancelled).
final _usedCouponsProvider =
    FutureProvider.autoDispose<List<_UsedCoupon>>((ref) async {
  final page = await ref.watch(bookingRepositoryProvider).list(limit: 50);
  return [
    for (final b in page.items)
      if (b.couponCode != null && b.status.apiValue != 'cancelled')
        _UsedCoupon(b.couponCode!, b.id, b.code, b.discountAmount),
  ];
});

class _CouponTile extends StatelessWidget {
  const _CouponTile({required this.coupon});

  final AvailableCoupon coupon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final details = <String>[
      if (coupon.minOrderAmount > 0)
        'Min. booking ${formatMoney(coupon.minOrderAmount)}',
      if (coupon.isPercent && coupon.maxDiscount != null)
        'Up to ${formatMoney(coupon.maxDiscount!)}',
      if (coupon.startsAt != null && coupon.startsAt!.isAfter(DateTime.now()))
        'Starts ${formatDate(coupon.startsAt!)}',
      if (coupon.endsAt != null) 'Valid till ${formatDate(coupon.endsAt!)}',
    ];
    return Card(
      key: ValueKey('coupon-${coupon.code}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_offer, color: scheme.primary),
                const SizedBox(width: 8),
                Text(coupon.offerLabel, style: textTheme.titleMedium),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: coupon.code));
                    if (context.mounted) {
                      showSuccessSnack(context, '${coupon.code} copied');
                    }
                  },
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  label: Text(coupon.code),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                ),
              ],
            ),
            if (coupon.description != null) ...[
              const SizedBox(height: 6),
              Text(coupon.description!, style: textTheme.bodyMedium),
            ],
            if (details.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(details.join(' · '), style: textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
