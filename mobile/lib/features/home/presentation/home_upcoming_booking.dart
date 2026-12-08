import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brand_logo.dart' show BrandAssets;
import '../../../data/models/enums.dart';
import '../../booking/presentation/booking_widgets.dart';
import '../../booking/providers/booking_providers.dart';
import 'home_style.dart';

/// "Upcoming Booking": the customer's next unfinished booking with its status,
/// the service, the date and time. Tapping opens the booking. Nothing shows
/// when there is no such booking, or while it loads or cannot be loaded.
class UpcomingBookingCard extends ConsumerWidget {
  const UpcomingBookingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bookings = ref.watch(activeBookingsProvider).valueOrNull ?? const [];
    if (bookings.isEmpty) return const SizedBox.shrink();
    final booking = bookings.first;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final navy = dark ? null : HomeColors.navy;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: HomeCard(
        key: const ValueKey('home-upcoming'),
        radius: 18,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: () => context.push(AppRoutes.booking(booking.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: dark
                        ? scheme.surfaceContainerHigh
                        : HomeColors.softBlue,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.event_note_outlined,
                    color: HomeColors.blue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Upcoming Booking',
                    style: textTheme.titleMedium?.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                ),
                BookingStatusChip(status: booking.status),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    booking.vehicleType == VehicleType.bike
                        ? BrandAssets.bike
                        : BrandAssets.scooter,
                    width: 84,
                    height: 62,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      width: 84,
                      height: 62,
                      child: Icon(Icons.two_wheeler, color: HomeColors.blue),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking.serviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Icons.event_outlined,
                              size: 16, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${formatDate(booking.date)} • ${booking.timeLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  textTheme.bodyMedium?.copyWith(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: navy),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
