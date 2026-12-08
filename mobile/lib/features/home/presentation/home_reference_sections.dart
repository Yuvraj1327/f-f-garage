import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../data/models/catalog.dart';
import '../../booking/providers/booking_providers.dart';
import '../../catalog/presentation/service_card.dart';
import '../../experience/providers/experience_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import 'home_style.dart';

// ---- Maintenance reminder ---------------------------------------------------------

/// "Maintenance Reminder - ... is due in 15 days." with a View Details button.
/// Built from the customer's real reminders; nothing shows without one.
class MaintenanceReminderCard extends ConsumerWidget {
  const MaintenanceReminderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider).valueOrNull ?? const [];
    final pending = [
      for (final r in reminders)
        if (!r.isDone) r
    ]..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    if (pending.isEmpty) return const SizedBox.shrink();
    final next = pending.first;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due =
        DateTime(next.dueDate.year, next.dueDate.month, next.dueDate.day);
    final days = due.difference(today).inDays;
    final when = days == 0
        ? 'is due today.'
        : days > 0
            ? 'is due in $days ${days == 1 ? 'day' : 'days'}.'
            : 'is ${-days} ${days == -1 ? 'day' : 'days'} overdue.';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: HomeCard(
        key: const ValueKey('home-reminder'),
        color: dark ? null : const Color(0xFFEAF2FF),
        onTap: () => context.push(AppRoutes.reminders),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Row(
          children: [
            const _CalendarBell(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Maintenance Reminder',
                      maxLines: 1,
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: dark ? null : HomeColors.navy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${next.title} $when',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              key: const ValueKey('reminder-details'),
              onPressed: () => context.push(AppRoutes.reminders),
              style: OutlinedButton.styleFrom(
                foregroundColor: HomeColors.blue,
                backgroundColor: dark ? null : Colors.white,
                side: const BorderSide(color: HomeColors.blue),
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: textTheme.labelLarge?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('View Details'),
                  Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarBell extends StatelessWidget {
  const _CalendarBell();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 52,
        height: 48,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: 4,
              child: Container(
                width: 42,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF93C5FD), width: 2),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: HomeColors.blue,
                  size: 26,
                ),
              ),
            ),
            const Positioned(
              right: 0,
              bottom: -2,
              child: Icon(
                Icons.notifications_active_rounded,
                color: Color(0xFFF59E0B),
                size: 28,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Popular services -------------------------------------------------------------

/// Popular services as wide cards, one under the other: picture, name, short
/// text, price (with the old price struck through) and a "Book" button.
class PopularServicesRow extends StatelessWidget {
  const PopularServicesRow({super.key, required this.services});

  final List<GarageService> services;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('popular-services'),
      children: [
        for (final service in services)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PopularCard(service: service),
          ),
      ],
    );
  }
}

class _PopularCard extends ConsumerWidget {
  const _PopularCard({required this.service});

  final GarageService service;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final packages = activePackages(service);
    final cheapest = packages.isEmpty
        ? null
        : packages.reduce((a, b) => a.price <= b.price ? a : b);
    final inCart = ref.watch(bookingFlowProvider).service?.id == service.id;
    final vehicle = ref.watch(selectedVehicleProvider);
    final fits =
        vehicle == null || service.supports(vehicle.make, vehicle.model);
    void open() => context.push(AppRoutes.serviceDetail(service.id));
    final discount = cheapest?.discountLabel;
    final navy = dark ? null : HomeColors.navy;
    return HomeCard(
      key: ValueKey('service-${service.id}'),
      padding: const EdgeInsets.all(12),
      radius: 18,
      onTap: open,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ServiceImage(service: service, size: 92),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: navy,
                  ),
                ),
                if (service.cardText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      service.cardText!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(fontSize: 12.5),
                    ),
                  ),
                const SizedBox(height: 6),
                if (cheapest == null)
                  Text('Not available', style: textTheme.bodySmall)
                else
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 6,
                    children: [
                      Text(
                        formatMoney(cheapest.price),
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: HomeColors.blue,
                        ),
                      ),
                      if (cheapest.hasDiscount)
                        Text(
                          formatMoney(cheapest.originalPrice!),
                          style: textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      if (discount != null)
                        Container(
                          key: ValueKey('discount-${service.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            discount,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _BookButton(
            key: ValueKey(inCart ? 'added-${service.id}' : 'add-${service.id}'),
            added: inCart,
            onPressed: cheapest == null || !fits
                ? null
                : inCart
                    ? () {
                        ref.read(bookingFlowProvider.notifier).reset();
                        showSnack(context, '${service.name} removed.');
                      }
                    : () => addServiceToCart(context, ref, service),
          ),
        ],
      ),
    );
  }
}

/// The blue pill at the right of a popular-service card: "Book", or "Added"
/// (tap to remove) once the service is in the cart.
class _BookButton extends StatelessWidget {
  const _BookButton({super.key, required this.added, required this.onPressed});

  final bool added;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: added ? 'Added, tap to remove' : 'Add to cart',
      child: ExcludeSemantics(
        child: Material(
          color: onPressed == null ? const Color(0xFFCBD5E1) : HomeColors.blue,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onPressed,
            child: SizedBox(
              width: 84,
              height: 42,
              child: Center(
                child: added
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check, size: 18, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Added',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      )
                    : const Text(
                        'Book',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- Coupon promo -----------------------------------------------------------------

/// "Save More on Your Next Service!": the best available coupon with its code
/// (tap to copy) and an Apply Now button. Nothing shows without a coupon.
class CouponPromoCard extends ConsumerWidget {
  const CouponPromoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(availableCouponsProvider).valueOrNull ?? const [];
    if (offers.isEmpty) return const SizedBox.shrink();
    final c = offers.first;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final navy = dark ? Colors.white : HomeColors.navy;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: HomeCard(
        key: ValueKey('home-offer-${c.code}'),
        color: dark ? null : const Color(0xFFFFF1F2),
        onTap: () => context.push(AppRoutes.offers),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const _Gift(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Save More on Your Next Service!',
                    style: textTheme.titleMedium?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      style: textTheme.bodySmall?.copyWith(fontSize: 12),
                      children: [
                        const TextSpan(text: 'Use code '),
                        TextSpan(
                          text: c.code,
                          style: const TextStyle(
                            color: HomeColors.blue,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(text: ' and get '),
                        TextSpan(
                          text: c.offerLabel,
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const TextSpan(text: '.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _CodeChip(code: c.code),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('apply-offer'),
                          onPressed: () => context.push(AppRoutes.offers),
                          style: FilledButton.styleFrom(
                            backgroundColor: HomeColors.blue,
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            textStyle: textTheme.labelLarge?.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Apply Now'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CodeChip extends StatelessWidget {
  const _CodeChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('copy-code'),
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: code));
        if (context.mounted) showSnack(context, 'Code $code copied.');
      },
      child: CustomPaint(
        painter: const _DashedBorderPainter(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                code,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: HomeColors.blue,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.copy_rounded, size: 15, color: HomeColors.blue),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = HomeColors.blue;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      );
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => false;
}

class _Gift extends StatelessWidget {
  const _Gift();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF8A8A), Color(0xFFE11D48)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33E11D48),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.card_giftcard_rounded,
            size: 38, color: Colors.white),
      ),
    );
  }
}
