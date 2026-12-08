import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/payment.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes_booking.dart';
import '../support/fakes_driver.dart';
import '../support/fakes_experience.dart';
import '../support/fakes_payment.dart';
import '../support/pump_app.dart';

void _size(WidgetTester tester, double width, [double height = 900]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

AdminPayment _row(
  String id, {
  PaymentStatus status = PaymentStatus.successful,
  double amount = 500,
  bool needsReview = false,
  String? reason,
}) =>
    AdminPayment(
      payment: payment(id: id, status: status, amount: amount),
      customerId: 'c1',
      needsReview: needsReview,
      reviewReason: reason,
    );

bool _selected(WidgetTester tester, String key) {
  final destination = tester.widget<NavigationDestination>(
    find.byKey(ValueKey(key)),
  );
  // The bar marks the chosen destination through its selected icon.
  final bar = tester.widget<NavigationBar>(
    find.byKey(const ValueKey('admin-bottom-nav')),
  );
  return bar.destinations.indexOf(destination) == bar.selectedIndex;
}

void main() {
  group('bottom navigation', () {
    testWidgets('shows five fixed tabs on a phone', (tester) async {
      _size(tester, 400, 800);
      await AppHarness(role: UserRole.admin).pump(tester);
      for (final label in [
        'Dashboard',
        'Bookings',
        'Drivers',
        'Services',
        'More'
      ]) {
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('admin-bottom-nav')),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: label,
        );
      }
      expect(_selected(tester, 'admin-tab-dashboard'), isTrue);
      expect(find.byKey(const ValueKey('admin-menu')), findsOneWidget);
    });

    testWidgets('each tab opens its existing screen and is marked selected',
        (tester) async {
      _size(tester, 400, 800);
      await AppHarness(role: UserRole.admin).pump(tester);

      await tapKey(tester, 'admin-tab-bookings');
      expect(find.byKey(const ValueKey('booking-search')), findsOneWidget);
      expect(_selected(tester, 'admin-tab-bookings'), isTrue);
      expect(_selected(tester, 'admin-tab-dashboard'), isFalse);

      await tapKey(tester, 'admin-tab-drivers');
      expect(find.text('Add driver'), findsOneWidget);
      expect(_selected(tester, 'admin-tab-drivers'), isTrue);

      await tapKey(tester, 'admin-tab-services');
      expect(find.text('Add service'), findsOneWidget);
      expect(_selected(tester, 'admin-tab-services'), isTrue);

      await tapKey(tester, 'admin-tab-dashboard');
      expect(find.text('Quick actions'), findsOneWidget);
      expect(_selected(tester, 'admin-tab-dashboard'), isTrue);
    });

    testWidgets('is not shown on a wide screen (the sidebar takes over)',
        (tester) async {
      _size(tester, 800, 900);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
    });

    testWidgets('fits a 320dp phone without overflow', (tester) async {
      _size(tester, 320, 640);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-tab-more');
      expect(tester.takeException(), isNull);
    });
  });

  group('More menu', () {
    testWidgets('lists every extra screen in the sidebar groups',
        (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-tab-more');
      expect(find.byKey(const ValueKey('admin-more-menu')), findsOneWidget);

      // The four tabbed sections are not repeated; everything else is here.
      for (final name in [
        'customers',
        'coupons',
        'banners',
        'reviews',
        'areas',
        'availability',
        'garage',
        'payments',
        'analytics',
        'refunds',
        'reports',
        'notifications',
        'settings',
        'profile',
        'logout',
      ]) {
        expect(find.byKey(ValueKey('more-$name')), findsOneWidget,
            reason: name);
      }
      for (final name in ['dashboard', 'bookings', 'drivers', 'services']) {
        expect(find.byKey(ValueKey('more-$name')), findsNothing, reason: name);
      }
      for (final group in [
        'OPERATIONS',
        'CATALOGUE & MARKETING',
        'BUSINESS SETUP',
        'FINANCE & REPORTS',
        'SYSTEM',
      ]) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
    });

    testWidgets('opens the chosen screen and highlights More', (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-coupons');
      expect(find.byKey(const ValueKey('admin-more-menu')), findsNothing);
      expect(find.byKey(const ValueKey('new-coupon')), findsOneWidget);
      expect(_selected(tester, 'admin-tab-more'), isTrue);

      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-areas');
      expect(find.text('Add PIN code'), findsOneWidget);

      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-availability');
      expect(find.text('Time slots'), findsOneWidget);

      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-garage');
      expect(find.byKey(const ValueKey('garage-name')), findsOneWidget);

      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-settings');
      expect(find.text('Change password'), findsOneWidget);
    });

    testWidgets('Logout asks first and signs out', (tester) async {
      _size(tester, 400, 1800);
      final harness = AppHarness(role: UserRole.admin);
      await harness.pump(tester);
      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-logout');
      expect(find.text('Sign out?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(harness.gateway.hasSession, isTrue);

      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-logout');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(harness.gateway.hasSession, isFalse);
    });

    testWidgets('Admin Profile opens on top and Back returns', (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-profile');
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quick actions'), findsOneWidget);
    });
  });

  group('management screens in More', () {
    // More entry -> a widget only that screen has.
    const screens = {
      'customers': 'customers-search',
      'reviews': 'reviews-search',
      'analytics': 'analytics',
      'refunds': 'refunds-search',
      'reports': 'reports',
      'notifications': 'mark-all-read',
    };
    for (final entry in screens.entries) {
      testWidgets('${entry.key} opens its own screen', (tester) async {
        _size(tester, 400, 1800);
        await AppHarness(role: UserRole.admin).pump(tester);
        await tapKey(tester, 'admin-tab-more');
        await tapKey(tester, 'more-${entry.key}');
        expect(find.byKey(ValueKey(entry.value)), findsOneWidget);
        expect(find.text('What the backend needs'), findsNothing);
        expect(_selected(tester, 'admin-tab-more'), isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('payments', () {
    testWidgets('lists payments and filters by status', (tester) async {
      _size(tester, 400, 900);
      final repo = FakePaymentRepository(FakeBookingRepository());
      repo.adminPayments = [
        _row('p1', amount: 499),
        _row('p2', status: PaymentStatus.failed, amount: 250),
        _row('p3',
            status: PaymentStatus.pending,
            amount: 120,
            needsReview: true,
            reason: 'Amount mismatch'),
      ];
      await AppHarness(role: UserRole.admin, paymentRepo: repo).pump(tester);
      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-payments');

      expect(find.byKey(const ValueKey('payment-p1')), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-p2')), findsOneWidget);
      expect(find.text('3 payments'), findsOneWidget);
      expect(find.text('Amount mismatch'), findsOneWidget);

      // The chips scroll sideways: bring the row's far end into view.
      Future<void> filter(String key) async {
        await tester.drag(
          find.byKey(const ValueKey('payment-filters')),
          const Offset(-500, 0),
        );
        await tester.pumpAndSettle();
        await tapKey(tester, key);
      }

      await filter('payment-filter-failed');
      expect(repo.adminListCalls.last.status, PaymentStatus.failed);
      expect(find.byKey(const ValueKey('payment-p2')), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-p1')), findsNothing);

      await filter('payment-filter-review');
      expect(repo.adminListCalls.last.needsReview, isTrue);
      expect(find.byKey(const ValueKey('payment-p3')), findsOneWidget);
      expect(find.byKey(const ValueKey('payment-p2')), findsNothing);
    });

    testWidgets('has an empty state', (tester) async {
      _size(tester, 400, 900);
      await AppHarness(role: UserRole.admin).pump(tester);
      goTo(tester, AppRoutes.adminPayments);
      await tester.pumpAndSettle();
      expect(find.textContaining('No payments yet'), findsOneWidget);
    });

    testWidgets('shows an error with Retry', (tester) async {
      _size(tester, 400, 900);
      final repo = FakePaymentRepository(FakeBookingRepository());
      repo.adminListError = ApiException.invalidResponse();
      await AppHarness(role: UserRole.admin, paymentRepo: repo).pump(tester);
      goTo(tester, AppRoutes.adminPayments);
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);

      repo.adminListError = null;
      repo.adminPayments = [_row('p1')];
      await tapText(tester, 'Retry');
      expect(find.byKey(const ValueKey('payment-p1')), findsOneWidget);
    });

    testWidgets('loads more pages', (tester) async {
      _size(tester, 400, 900);
      final repo = FakePaymentRepository(FakeBookingRepository());
      repo.adminPayments = [for (var i = 0; i < 30; i++) _row('p$i')];
      await AppHarness(role: UserRole.admin, paymentRepo: repo).pump(tester);
      goTo(tester, AppRoutes.adminPayments);
      await tester.pumpAndSettle();
      expect(find.text('30 payments'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('payments-load-more')),
        400,
        scrollable: find.byType(Scrollable).last,
      );
      await tapKey(tester, 'payments-load-more');
      expect(repo.adminListCalls.last.offset, 25);
      expect(find.byKey(const ValueKey('payments-load-more')), findsNothing);
    });
  });

  group('banners', () {
    testWidgets('lists banners, switches one off and deletes one',
        (tester) async {
      _size(tester, 400, 900);
      final experience = FakeExperienceRepository()
        ..bannerList = [
          banner(id: 'b1', title: 'Monsoon offer'),
          banner(id: 'b2', title: 'Free pickup'),
        ];
      await AppHarness(role: UserRole.admin, experience: experience)
          .pump(tester);
      await tapKey(tester, 'admin-tab-more');
      await tapKey(tester, 'more-banners');
      expect(find.text('Monsoon offer'), findsOneWidget);
      expect(find.text('Free pickup'), findsOneWidget);

      await tapKey(tester, 'banner-switch-b1');
      expect(experience.bannerSaves.single.id, 'b1');
      expect(experience.bannerSaves.single.body, {'is_active': false});
      expect(find.text('Inactive'), findsOneWidget);

      await tapKey(tester, 'banner-delete-b2');
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(experience.deletedBanners, ['b2']);
      expect(find.text('Free pickup'), findsNothing);
    });

    testWidgets('creates a banner', (tester) async {
      _size(tester, 400, 900);
      final experience = FakeExperienceRepository();
      await AppHarness(role: UserRole.admin, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.adminBanners);
      await tester.pumpAndSettle();
      expect(find.textContaining('No banners yet'), findsOneWidget);

      await tapKey(tester, 'new-banner');
      await tapKey(tester, 'banner-save');
      expect(find.text('Enter the title'), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('banner-title')), 'Diwali offer');
      await tapKey(tester, 'banner-save');
      expect(experience.bannerSaves.single.id, isNull);
      expect(experience.bannerSaves.single.body['title'], 'Diwali offer');
      expect(experience.bannerSaves.single.body['destination'], 'services');
      expect(find.text('Diwali offer'), findsOneWidget);
    });

    testWidgets('shows an error with Retry', (tester) async {
      _size(tester, 400, 900);
      final experience = FakeExperienceRepository()
        ..error = ApiException.invalidResponse();
      await AppHarness(role: UserRole.admin, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.adminBanners);
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('dashboard', () {
    testWidgets('shows the revenue overview from real totals', (tester) async {
      _size(tester, 400, 1800);
      final harness = AppHarness(
        role: UserRole.admin,
        dashboard: FakeDashboardRepository(
          FakeAdminBookingRepository(),
          FakeAdminDriverRepository(),
          collected: 2000,
          refunded: 500,
        ),
      );
      await harness.pump(tester);
      expect(find.text('Revenue overview'), findsOneWidget);
      expect(find.text('Booking status breakdown'), findsOneWidget);
      expect(find.text('Recent bookings'), findsOneWidget);
      expect(find.text('Total revenue'), findsOneWidget);
      expect(find.byKey(const ValueKey('revenue-figures')), findsOneWidget);
      expect(find.textContaining('1500'), findsWidgets);
    });

    testWidgets('revenue overview is empty before any payment', (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('revenue-empty')), findsOneWidget);
    });
  });

  group('admin-only access', () {
    final routes = [
      AppRoutes.adminBanners,
      AppRoutes.adminPayments,
      AppRoutes.adminCustomers,
      AppRoutes.adminReviews,
      AppRoutes.adminAnalytics,
      AppRoutes.adminRefunds,
      AppRoutes.adminReports,
      AppRoutes.adminNotifications,
    ];

    for (final role in [UserRole.driver, UserRole.customer]) {
      testWidgets('a ${role.name} cannot open any new admin page',
          (tester) async {
        _size(tester, 400, 900);
        await AppHarness(role: role).pump(tester);
        for (final route in routes) {
          goTo(tester, route);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing,
              reason: route);
          expect(find.byKey(const ValueKey('admin-menu')), findsNothing,
              reason: route);
        }
      });
    }
  });
}
