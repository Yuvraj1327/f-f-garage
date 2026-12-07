import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/preferences/app_preferences.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/enums.dart';
import '../../../data/providers/data_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';

/// Active services (with active packages and charges) for customers.
/// The family key is the vehicle-type filter; null = all.
final browseServicesProvider = FutureProvider.autoDispose
    .family<List<GarageService>, VehicleType?>(
  (ref, type) {
    // Keep the list for a couple of minutes after the screen closes, so going
    // back and forth does not re-download it; pull-to-refresh and Retry reload.
    final link = ref.keepAlive();
    final timer = Timer(const Duration(minutes: 2), link.close);
    ref.onDispose(timer.cancel);
    return ref.watch(catalogRepositoryProvider).browse(vehicleType: type);
  },
);

/// The active categories in the admin's order (drives the repair rail).
final categoriesProvider = FutureProvider.autoDispose<List<ServiceCategory>>(
  (ref) => ref.watch(catalogRepositoryProvider).browseCategories(),
);

/// Every category, switched off ones too (admin screens).
final adminCategoriesProvider =
    FutureProvider.autoDispose<List<ServiceCategory>>(
  (ref) => ref.watch(catalogRepositoryProvider).adminCategories(),
);

final browseServiceProvider =
    FutureProvider.autoDispose.family<GarageService, String>(
  (ref, id) => ref.watch(catalogRepositoryProvider).browseOne(id),
);

/// The vehicle type chosen by hand on the service screen (when the customer
/// has no saved vehicle, or wants to look at the other kind). Null = follow
/// the selected vehicle.
final catalogTypeOverrideProvider = StateProvider<VehicleType?>((ref) => null);

/// Which kind of vehicle the service screen lists services for: the chosen
/// type, else the selected saved vehicle's type, else scooter.
final catalogVehicleTypeProvider = Provider.autoDispose<VehicleType>((ref) {
  final override = ref.watch(catalogTypeOverrideProvider);
  if (override != null) return override;
  return ref.watch(selectedVehicleProvider)?.type ?? VehicleType.scooter;
});

/// The services the customer opened most recently (newest first, kept on this
/// phone). Only ids are stored; the names and prices always come from the
/// catalogue, so a service that was switched off simply drops out of the list.
class RecentlyViewedController extends Notifier<List<String>> {
  static const String key = 'recent_services';
  static const int limit = 8;

  @override
  List<String> build() {
    final raw = ref.watch(preferencesStoreProvider).getString(key) ?? '';
    return raw.isEmpty ? const [] : raw.split(',');
  }

  Future<void> add(String id) async {
    if (state.isNotEmpty && state.first == id) return;
    state = [id, ...state.where((e) => e != id)].take(limit).toList();
    await ref.read(preferencesStoreProvider).setString(key, state.join(','));
  }
}

final recentlyViewedProvider =
    NotifierProvider<RecentlyViewedController, List<String>>(
  RecentlyViewedController.new,
);
