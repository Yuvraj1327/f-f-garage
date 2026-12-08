import 'package:ff_garage/app/app.dart';
import 'package:ff_garage/app/router/app_router.dart';
import 'package:ff_garage/core/config/app_config.dart';
import 'package:ff_garage/core/media/image_picker_service.dart';
import 'package:ff_garage/core/preferences/app_preferences.dart';
import 'package:ff_garage/core/providers/core_providers.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/user_profile.dart';
import 'package:ff_garage/data/providers/data_providers.dart';
import 'package:ff_garage/features/maps/map_providers.dart';
import 'package:ff_garage/features/notifications/providers/notification_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'fakes_admin_management.dart';
import 'fakes_booking.dart';
import 'fakes_catalog.dart';
import 'fakes_driver.dart';
import 'fakes_experience.dart';
import 'fakes_garage.dart';
import 'fakes_maps.dart';
import 'fakes_notification.dart';
import 'fakes_payment.dart';
import 'fakes_support.dart';
import 'fakes_vehicles.dart';

class AppHarness {
  AppHarness({
    required this.role,
    FakeCatalogRepository? catalog,
    FakeServiceAreaRepository? areas,
    FakeAvailabilityRepository? availability,
    FakeBookingRepository? bookingRepo,
    FakePaymentRepository? paymentRepo,
    FakeCheckoutLauncher? launcher,
    FakeAdminBookingRepository? adminBookings,
    FakeAdminDriverRepository? adminDrivers,
    FakeDashboardRepository? dashboard,
    FakeDriverWorkRepository? driverWork,
    FakeNotificationRepository? notifications,
    FakeNotificationRepository? adminNotifications,
    FakeAdminManagementRepository? management,
    FakeReviewRepository? reviewRepo,
    FakeSupportRepository? support,
    FakeContactLauncher? contactLauncher,
    FakeMapsRepository? maps,
    FakeLocationService? location,
    FakeGarageSettingsRepository? garage,
    FakeVehicleRepository? vehicles,
    FakeExperienceRepository? experience,
    FakeImagePicker? imagePicker,
    MemoryPreferences? preferences,
    UserProfile? profile,
    this.overrides = const [],
    this.mapsEnabled = false,
    Duration? pollInterval,
  })  : profileRepo = FakeProfileRepository(profile ?? profileFor(role)),
        imagePicker = imagePicker ?? FakeImagePicker(),
        garage = garage ?? FakeGarageSettingsRepository(),
        vehicles = vehicles ?? FakeVehicleRepository(),
        experience = experience ?? FakeExperienceRepository(),
        preferences = preferences ?? MemoryPreferences(),
        maps = maps ?? FakeMapsRepository(),
        location = location ?? FakeLocationService(),
        support = support ?? FakeSupportRepository(),
        contactLauncher = contactLauncher ?? FakeContactLauncher(),
        notifications = notifications ?? FakeNotificationRepository(),
        adminNotifications = adminNotifications ?? FakeNotificationRepository(),
        management = management ?? FakeAdminManagementRepository(),
        reviewRepo = reviewRepo ?? FakeReviewRepository(),
        pollInterval = pollInterval ?? const Duration(days: 1),
        adminBookings = adminBookings ?? FakeAdminBookingRepository(),
        adminDrivers = adminDrivers ?? FakeAdminDriverRepository(),
        driverWork = driverWork ?? FakeDriverWorkRepository(),
        bookingRepo = bookingRepo ?? FakeBookingRepository(),
        launcher = launcher ?? FakeCheckoutLauncher(),
        catalog = catalog ?? FakeCatalogRepository([service()]),
        areas = areas ?? FakeServiceAreaRepository([]),
        availability = availability ?? FakeAvailabilityRepository() {
    this.paymentRepo = paymentRepo ?? FakePaymentRepository(this.bookingRepo);
    this.dashboard =
        dashboard ?? FakeDashboardRepository(this.adminBookings, this.adminDrivers);
  }

  final UserRole role;

  /// The signed-in account's profile as the server returns it.
  final FakeProfileRepository profileRepo;

  /// Extra provider overrides (repositories a test replaces).
  final List<Override> overrides;
  final FakeCatalogRepository catalog;
  final FakeServiceAreaRepository areas;
  final FakeAvailabilityRepository availability;
  final FakeBookingRepository bookingRepo;
  late final FakePaymentRepository paymentRepo;
  final FakeCheckoutLauncher launcher;
  final FakeAdminBookingRepository adminBookings;
  final FakeAdminDriverRepository adminDrivers;
  late final FakeDashboardRepository dashboard;
  final FakeDriverWorkRepository driverWork;
  final FakeNotificationRepository notifications;

  /// The signed-in administrator's own notification feed.
  final FakeNotificationRepository adminNotifications;

  /// Customers, reviews, revenue, refunds and reports for administrators.
  final FakeAdminManagementRepository management;

  /// A customer's own review of a booking.
  final FakeReviewRepository reviewRepo;
  final FakeSupportRepository support;
  final FakeContactLauncher contactLauncher;
  final FakeMapsRepository maps;
  final FakeLocationService location;
  final FakeGarageSettingsRepository garage;
  final FakeVehicleRepository vehicles;
  final FakeExperienceRepository experience;
  final FakeImagePicker imagePicker;

  /// The device's saved settings. Pass the same object to a second harness to
  /// mimic restarting the app.
  final MemoryPreferences preferences;

  /// True gives the app a Maps key for the test platform, so map screens show
  /// a [FakeMapView] instead of the "maps are off" fallbacks.
  final bool mapsEnabled;
  final FakeMapView mapView = FakeMapView();

  /// How often screens check for booking updates. Long by default so no test
  /// sees a surprise reload; tests of live updates pass a short one.
  final Duration pollInterval;
  final FakeAuthGateway gateway = FakeAuthGateway(hasStoredSession: true);

  /// Starts the whole app signed in as [role] and settles on the home screen.
  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig(
              apiBaseUrl: 'http://x',
              supabaseUrl: 'http://x',
              supabaseAnonKey: 'anon',
              // Widget tests run as Android: that is the key that counts.
              mapsKeyAndroid: mapsEnabled ? 'test-maps-key' : '',
            ),
          ),
          mapsRepositoryProvider.overrideWithValue(maps),
          locationServiceProvider.overrideWithValue(location),
          mapViewBuilderProvider.overrideWithValue(mapView.build),
          authGatewayProvider.overrideWithValue(gateway),
          profileRepositoryProvider.overrideWithValue(profileRepo),
          catalogRepositoryProvider.overrideWithValue(catalog),
          imagePickerServiceProvider.overrideWithValue(imagePicker),
          serviceAreaRepositoryProvider.overrideWithValue(areas),
          availabilityRepositoryProvider.overrideWithValue(availability),
          bookingRepositoryProvider.overrideWithValue(bookingRepo),
          paymentRepositoryProvider.overrideWithValue(paymentRepo),
          checkoutLauncherProvider.overrideWithValue(launcher),
          adminBookingRepositoryProvider.overrideWithValue(adminBookings),
          adminDriverRepositoryProvider.overrideWithValue(adminDrivers),
          dashboardRepositoryProvider.overrideWithValue(dashboard),
          driverWorkRepositoryProvider.overrideWithValue(driverWork),
          notificationRepositoryProvider.overrideWithValue(notifications),
          adminNotificationRepositoryProvider
              .overrideWithValue(adminNotifications),
          adminManagementRepositoryProvider.overrideWithValue(management),
          reviewRepositoryProvider.overrideWithValue(reviewRepo),
          supportRepositoryProvider.overrideWithValue(support),
          garageSettingsRepositoryProvider.overrideWithValue(garage),
          vehicleRepositoryProvider.overrideWithValue(vehicles),
          experienceRepositoryProvider.overrideWithValue(experience),
          preferencesStoreProvider.overrideWithValue(preferences),
          contactLauncherProvider.overrideWithValue(contactLauncher),
          trackingPollIntervalProvider.overrideWithValue(pollInterval),
          ...overrides,
        ],
        child: const FfGarageApp(),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.ensureVisible(finder.first);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// Opens the Services tab from wherever the customer is (the old home had a
/// "Browse services" button; the bottom bar replaced it).
Future<void> openServices(WidgetTester tester) async {
  final tab = find.byKey(const ValueKey('nav-services'));
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// Customer: Profile tab, then the row with [key] (Support, Settings and so on
/// now live inside Profile).
Future<void> openProfileItem(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(const ValueKey('nav-profile')));
  await tester.pumpAndSettle();
  final row = find.byKey(ValueKey(key));
  await tester.ensureVisible(row);
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> enter(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(field(label));
  await tester.enterText(field(label), text);
}

/// Navigates the running app like a deep link would.
void goTo(WidgetTester tester, String location) {
  final container = ProviderScope.containerOf(
    tester.element(find.byType(FfGarageApp)),
  );
  container.read(routerProvider).go(location);
}
