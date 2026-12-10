import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/preferences/app_preferences.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/models/availability.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/dashboard.dart';
import '../../../data/models/driver.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/service_area.dart';
import '../../../data/providers/data_providers.dart';
import '../../catalog/providers/catalog_providers.dart';
import '../../notifications/providers/notification_providers.dart';

/// Every service, including inactive ones, for the admin lists.
final adminServicesProvider =
    FutureProvider.autoDispose.family<List<GarageService>, VehicleType?>(
  (ref, type) =>
      ref.watch(catalogRepositoryProvider).adminList(vehicleType: type),
);

final adminServiceProvider =
    FutureProvider.autoDispose.family<GarageService, String>(
  (ref, id) => ref.watch(catalogRepositoryProvider).adminGet(id),
);

final adminAreasProvider = FutureProvider.autoDispose<List<ServiceArea>>(
  (ref) => ref.watch(serviceAreaRepositoryProvider).adminList(),
);

final adminSlotsProvider = FutureProvider.autoDispose<List<TimeSlot>>(
  (ref) => ref.watch(availabilityRepositoryProvider).slots(),
);

/// How far ahead the closures list looks.
const int closuresLookAheadDays = 180;

/// Closures and special openings from today onwards.
final adminExceptionsProvider =
    FutureProvider.autoDispose<List<AvailabilityException>>((ref) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return ref.watch(availabilityRepositoryProvider).exceptions(
        today,
        today.add(const Duration(days: closuresLookAheadDays)),
      );
});

/// Refreshes every catalogue list/detail after a change.
void refreshCatalog(WidgetRef ref) {
  ref.invalidate(adminServicesProvider);
  ref.invalidate(adminServiceProvider);
  // What customers see changes with it.
  ref.invalidate(browseServicesProvider);
  ref.invalidate(browseServiceProvider);
}

/// Every driver account, with how many open bookings each has.
final adminDriversProvider = FutureProvider.autoDispose<List<DriverAccount>>(
  (ref) => ref.watch(adminDriverRepositoryProvider).list(),
);

final adminDriverProvider =
    FutureProvider.autoDispose.family<DriverAccount, String>(
  (ref, id) => ref.watch(adminDriverRepositoryProvider).get(id),
);

/// One driver's open bookings (what an admin may need to move elsewhere).
final adminDriverOpenBookingsProvider =
    FutureProvider.autoDispose.family<BookingPage, String>(
  (ref, id) => ref.watch(adminBookingRepositoryProvider).driverBookings(id),
);

final adminBookingProvider = FutureProvider.autoDispose.family<Booking, String>(
  (ref, id) => ref.watch(adminBookingRepositoryProvider).get(id),
);

final adminAssignmentHistoryProvider =
    FutureProvider.autoDispose.family<List<AssignmentHistoryItem>, String>(
  (ref, id) => ref.watch(adminBookingRepositoryProvider).history(id),
);

/// Bumped when a booking or assignment changed, so open lists reload.
final adminBookingsRefreshProvider = StateProvider<int>((ref) => 0);

/// Reloads everything that shows a booking's driver or status after a change.
void refreshAdminBooking(WidgetRef ref, String bookingId) {
  ref.read(adminBookingsRefreshProvider.notifier).state++;
  ref.invalidate(adminBookingProvider(bookingId));
  ref.invalidate(adminAssignmentHistoryProvider(bookingId));
  ref.invalidate(adminDriversProvider);
  ref.invalidate(adminDriverProvider);
  ref.invalidate(adminDriverOpenBookingsProvider);
}

/// Reloads the driver list and driver details after an account change.
void refreshAdminDrivers(WidgetRef ref) {
  ref.invalidate(adminDriversProvider);
  ref.invalidate(adminDriverProvider);
}

/// Bookings per status, revenue and active drivers, worked out by the server.
final adminDashboardProvider =
    FutureProvider.autoDispose<AdminDashboard>((ref) {
  ref.watch(adminBookingsRefreshProvider);
  return ref.watch(dashboardRepositoryProvider).load();
});

/// How many days the dashboard's revenue sparkline covers (today included).
const int dashboardTrendDays = 7;

/// Net revenue per day over the last [dashboardTrendDays] days, oldest first,
/// for the small chart on the Total Revenue card. It is decoration: when the
/// request fails the card simply shows no chart.
final adminRevenueTrendProvider =
    FutureProvider.autoDispose<List<RevenuePoint>>((ref) async {
  ref.watch(adminBookingsRefreshProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final report = await ref.watch(adminManagementRepositoryProvider).revenue(
        from: today.subtract(const Duration(days: dashboardTrendDays - 1)),
        to: today,
        group: RevenueGroup.day,
      );
  return report.points;
});

/// How many recent bookings the dashboard lists.
const int dashboardRecentCount = 6;

/// The newest bookings, for the dashboard (the server lists newest first).
final adminRecentBookingsProvider =
    FutureProvider.autoDispose<List<Booking>>((ref) async {
  ref.watch(adminBookingsRefreshProvider);
  final page = await ref
      .watch(adminBookingRepositoryProvider)
      .list(limit: dashboardRecentCount);
  return page.items;
});

/// One customer with their latest bookings.
final adminCustomerProvider =
    FutureProvider.autoDispose.family<AdminCustomerDetail, String>(
  (ref, id) => ref.watch(adminManagementRepositoryProvider).customer(id),
);

/// Review totals and the star breakdown above the reviews list.
final adminReviewSummaryProvider = FutureProvider.autoDispose<ReviewSummary>(
  (ref) => ref.watch(adminManagementRepositoryProvider).reviewSummary(),
);

/// How many of the administrator's own notifications are unread. It checks again
/// every [trackingPollIntervalProvider] while something is watching it.
final adminUnreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  if (ref.watch(notificationPrefsProvider.select((p) => p.autoRefresh))) {
    final timer =
        Timer(ref.watch(trackingPollIntervalProvider), ref.invalidateSelf);
    ref.onDispose(timer.cancel);
  }
  return ref.watch(adminNotificationRepositoryProvider).unreadCount();
});
