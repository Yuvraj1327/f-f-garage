import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/experience.dart';
import '../../../data/providers/data_providers.dart';

/// Banners an admin set up for the home screen.
final bannersProvider = FutureProvider.autoDispose<List<HomeBanner>>(
  (ref) => ref.watch(experienceRepositoryProvider).banners(),
);

/// FAQs an admin wrote (empty = none configured yet).
final faqsProvider = FutureProvider.autoDispose<List<Faq>>(
  (ref) => ref.watch(experienceRepositoryProvider).faqs(),
);

/// Coupons the signed-in customer can still use.
final availableCouponsProvider =
    FutureProvider.autoDispose<List<AvailableCoupon>>(
  (ref) => ref.watch(experienceRepositoryProvider).availableCoupons(),
);

final paymentHistoryProvider =
    FutureProvider.autoDispose<List<PaymentHistoryItem>>(
  (ref) => ref.watch(experienceRepositoryProvider).paymentHistory(),
);

final addressesProvider = FutureProvider.autoDispose<List<SavedAddress>>(
  (ref) => ref.watch(experienceRepositoryProvider).addresses(),
);

final remindersProvider =
    FutureProvider.autoDispose<List<MaintenanceReminder>>(
  (ref) => ref.watch(experienceRepositoryProvider).reminders(),
);

/// The service history of one saved vehicle.
final vehicleHistoryProvider =
    FutureProvider.autoDispose.family<VehicleHistory, String>(
  (ref, vehicleId) =>
      ref.watch(experienceRepositoryProvider).vehicleHistory(vehicleId),
);
