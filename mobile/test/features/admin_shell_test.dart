import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/pump_app.dart';

void _size(WidgetTester tester, double width, [double height = 900]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

const _entries = {
  'side-dashboard': 'Dashboard',
  'side-bookings': 'Bookings',
  'side-drivers': 'Drivers',
  'side-services': 'Services',
  'side-customers': 'Customers',
  'side-coupons': 'Coupons',
  'side-banners': 'Banners',
  'side-reviews': 'Reviews',
  'side-areas': 'Service Areas',
  'side-availability': 'Availability',
  'side-garage': 'Garage Details',
  'side-payments': 'Payments',
  'side-analytics': 'Revenue Analytics',
  'side-refunds': 'Refunds',
  'side-reports': 'Reports',
  'side-notifications': 'Notifications',
  'side-settings': 'Settings',
  'side-profile': 'Admin Profile',
  'side-logout': 'Logout',
};

void main() {
  group('desktop', () {
    testWidgets('shows the full sidebar with every section, grouped',
        (tester) async {
      _size(tester, 1400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);

      for (final entry in _entries.entries) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey(entry.key)),
            matching: find.text(entry.value),
          ),
          findsOneWidget,
          reason: entry.value,
        );
      }
      for (final group in [
        'OVERVIEW',
        'OPERATIONS',
        'CATALOGUE & MARKETING',
        'BUSINESS SETUP',
        'FINANCE & REPORTS',
        'SYSTEM',
      ]) {
        expect(find.text(group), findsOneWidget);
      }
      expect(find.byType(Drawer), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
    });

    testWidgets('the menu button collapses it to icons and back',
        (tester) async {
      _size(tester, 1400);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.text('OPERATIONS'), findsOneWidget);

      await tapKey(tester, 'admin-menu');
      expect(find.text('OPERATIONS'), findsNothing);
      expect(find.byKey(const ValueKey('side-bookings')), findsOneWidget);
      expect(find.byTooltip('Bookings'), findsOneWidget);

      await tapKey(tester, 'admin-menu');
      expect(find.text('OPERATIONS'), findsOneWidget);
    });

    testWidgets('starts as a slim rail on a tablet', (tester) async {
      _size(tester, 800);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.text('OPERATIONS'), findsNothing);
      expect(find.byKey(const ValueKey('side-drivers')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('every sidebar entry opens its existing screen',
        (tester) async {
      _size(tester, 1400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);

      await tapKey(tester, 'side-bookings');
      expect(find.byKey(const ValueKey('booking-search')), findsOneWidget);
      await tapKey(tester, 'side-drivers');
      expect(find.text('Add driver'), findsOneWidget);
      await tapKey(tester, 'side-services');
      expect(find.text('Add service'), findsOneWidget);
      await tapKey(tester, 'side-coupons');
      expect(find.byKey(const ValueKey('new-coupon')), findsOneWidget);
      await tapKey(tester, 'side-areas');
      expect(find.text('Add PIN code'), findsOneWidget);
      await tapKey(tester, 'side-availability');
      expect(find.text('Time slots'), findsOneWidget);
      await tapKey(tester, 'side-garage');
      expect(find.byKey(const ValueKey('garage-name')), findsOneWidget);
      await tapKey(tester, 'side-settings');
      expect(find.text('Change password'), findsOneWidget);
      await tapKey(tester, 'side-payments');
      expect(find.byKey(const ValueKey('payment-filters')), findsOneWidget);
      await tapKey(tester, 'side-banners');
      expect(find.byKey(const ValueKey('new-banner')), findsOneWidget);
      await tapKey(tester, 'side-dashboard');
      expect(find.text('Quick Actions'), findsOneWidget);
    });

    testWidgets('the current section is marked selected', (tester) async {
      _size(tester, 1400);
      await AppHarness(role: UserRole.admin).pump(tester);
      Finder selected(String key) => find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.selected == true,
            ),
          );
      expect(selected('side-dashboard'), findsOneWidget);
      expect(selected('side-drivers'), findsNothing);
      await tapKey(tester, 'side-drivers');
      expect(selected('side-drivers'), findsOneWidget);
      expect(selected('side-dashboard'), findsNothing);
    });
  });

  group('mobile', () {
    testWidgets('uses a drawer, not a squeezed sidebar', (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('side-drivers')), findsNothing);
      expect(find.byKey(const ValueKey('admin-menu')), findsOneWidget);

      await tapKey(tester, 'admin-menu');
      expect(find.byType(Drawer), findsOneWidget);
      for (final key in _entries.keys) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      expect(
          find.descendant(of: find.byType(Drawer), matching: find.text('F&F Garage')),
          findsOneWidget);
    });

    testWidgets('the drawer groups the entries as specified', (tester) async {
      _size(tester, 400, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-menu');
      final groups = [
        'OVERVIEW',
        'OPERATIONS',
        'CATALOGUE & MARKETING',
        'BUSINESS SETUP',
        'FINANCE & REPORTS',
        'SYSTEM',
      ];
      double? previous;
      for (final group in groups) {
        expect(find.text(group), findsOneWidget, reason: group);
        final y = tester.getTopLeft(find.text(group)).dy;
        if (previous != null) expect(y, greaterThan(previous), reason: group);
        previous = y;
      }
      // Entries sit under the right headings.
      double top(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dy;
      double head(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('side-customers'), greaterThan(head('OPERATIONS')));
      expect(top('side-customers'), lessThan(head('CATALOGUE & MARKETING')));
      expect(top('side-banners'), greaterThan(head('CATALOGUE & MARKETING')));
      expect(top('side-banners'), lessThan(head('BUSINESS SETUP')));
      expect(top('side-payments'), greaterThan(head('FINANCE & REPORTS')));
      expect(top('side-payments'), lessThan(head('SYSTEM')));
      expect(top('side-logout'), greaterThan(head('SYSTEM')));
    });

    testWidgets('the drawer can sign out and open the admin profile',
        (tester) async {
      _size(tester, 400, 1800);
      final harness = AppHarness(role: UserRole.admin);
      await harness.pump(tester);
      await tapKey(tester, 'admin-menu');
      await tapKey(tester, 'side-logout');
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Sign out?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(harness.gateway.hasSession, isTrue);

      await tapKey(tester, 'admin-menu');
      await tapKey(tester, 'side-profile');
      expect(find.byKey(const ValueKey('admin-profile')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
      // Back returns to the admin screen it came from.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quick Actions'), findsOneWidget);
    });

    testWidgets('choosing an entry closes the drawer and opens the screen',
        (tester) async {
      _size(tester, 400, 800);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-menu');
      await tapKey(tester, 'side-drivers');
      expect(find.byType(Drawer), findsNothing);
      expect(find.text('Add driver'), findsOneWidget);
    });

    testWidgets('the dashboard does not overflow on a small phone',
        (tester) async {
      _size(tester, 320, 640);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('top bar', () {
    testWidgets('shows the page title and the profile menu', (tester) async {
      _size(tester, 1400);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Dashboard')),
        findsOneWidget,
      );
      await tapKey(tester, 'admin-profile-menu');
      expect(find.byKey(const ValueKey('admin-menu-settings')), findsOneWidget);
      expect(find.byKey(const ValueKey('admin-menu-signout')), findsOneWidget);
    });

    testWidgets('Settings in the profile menu opens settings', (tester) async {
      _size(tester, 1400);
      await AppHarness(role: UserRole.admin).pump(tester);
      await tapKey(tester, 'admin-profile-menu');
      await tapKey(tester, 'admin-menu-settings');
      expect(find.text('Change password'), findsOneWidget);
    });

    testWidgets('Sign out asks first, then signs out', (tester) async {
      _size(tester, 1400);
      final harness = AppHarness(role: UserRole.admin);
      await harness.pump(tester);
      await tapKey(tester, 'admin-profile-menu');
      await tapKey(tester, 'admin-menu-signout');
      expect(find.text('Sign out?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(harness.gateway.hasSession, isTrue);

      await tapKey(tester, 'admin-profile-menu');
      await tapKey(tester, 'admin-menu-signout');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(harness.gateway.hasSession, isFalse);
    });
  });

  group('role access', () {
    testWidgets('a driver cannot open any admin page', (tester) async {
      _size(tester, 1400);
      await AppHarness(role: UserRole.driver).pump(tester);
      for (final route in [
        AppRoutes.adminHome,
        AppRoutes.adminBookings,
        AppRoutes.adminDrivers,
        AppRoutes.adminServices,
        AppRoutes.adminCoupons,
        AppRoutes.adminAreas,
        AppRoutes.adminAvailability,
      ]) {
        goTo(tester, route);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('side-dashboard')), findsNothing,
            reason: route);
        expect(find.byKey(const ValueKey('nav-jobs')), findsOneWidget,
            reason: route);
      }
    });

    testWidgets('a customer cannot open the admin dashboard', (tester) async {
      await AppHarness(role: UserRole.customer).pump(tester);
      goTo(tester, AppRoutes.adminHome);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-dashboard')), findsNothing);
      expect(find.text('Quick Actions'), findsNothing);
    });
  });
}
