import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/features/admin/presentation/admin_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes_booking.dart';
import '../support/fakes_driver.dart';
import '../support/pump_app.dart';

void _size(WidgetTester tester, double width, [double height = 1000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Width of the widest page content (the Scaffold of the route on top).
double _pageWidth(WidgetTester tester) =>
    tester.getSize(find.byType(Scaffold).last).width;

const _widths = {'phone': 390.0, 'tablet': 820.0, 'desktop': 1400.0};

void main() {
  group('admin layout follows the window', () {
    testWidgets('phone: drawer button and bottom bar, no sidebar',
        (tester) async {
      _size(tester, _widths['phone']!);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsOneWidget);
      expect(find.byKey(const ValueKey('side-dashboard')), findsNothing);
      await tapKey(tester, 'admin-menu');
      expect(find.byType(Drawer), findsOneWidget);
    });

    testWidgets('tablet: slim icon rail, expandable to the full sidebar',
        (tester) async {
      _size(tester, _widths['tablet']!);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
      expect(find.byType(Drawer), findsNothing);
      expect(find.byKey(const ValueKey('side-bookings')), findsOneWidget);
      expect(find.text('OPERATIONS'), findsNothing);
      // The rail is narrow and the page uses the rest of the window.
      expect(
        tester.getSize(find.byKey(const ValueKey('side-dashboard'))).width,
        lessThan(80),
      );
      await tapKey(tester, 'admin-menu');
      expect(find.text('OPERATIONS'), findsOneWidget);
    });

    testWidgets('desktop: full sidebar with groups and labels, content centred',
        (tester) async {
      _size(tester, _widths['desktop']!, 1800);
      await AppHarness(role: UserRole.admin).pump(tester);
      expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
      expect(find.byType(Drawer), findsNothing);
      for (final group in [
        'OVERVIEW',
        'OPERATIONS',
        'CATALOGUE & MARKETING',
        'BUSINESS SETUP',
        'FINANCE & REPORTS',
        'SYSTEM',
      ]) {
        expect(find.text(group), findsOneWidget, reason: group);
      }
      // Sidebar (264) + page: the page really uses the wide window.
      expect(_pageWidth(tester), greaterThan(1000));
    });

    testWidgets('a page opened from a list keeps its readable width',
        (tester) async {
      _size(tester, _widths['desktop']!);
      final bookings = FakeAdminBookingRepository(bookings: [booking(id: 'b1')]);
      await AppHarness(role: UserRole.admin, adminBookings: bookings)
          .pump(tester);
      goTo(tester, AppRoutes.adminBooking('b1'));
      await tester.pumpAndSettle();
      expect(_pageWidth(tester), lessThanOrEqualTo(720));
      // ...and going back to a section gives the window back.
      goTo(tester, AppRoutes.adminBookings);
      await tester.pumpAndSettle();
      expect(_pageWidth(tester), greaterThan(1000));
    });

    for (final entry in _widths.entries) {
      testWidgets('every admin section fits a ${entry.key} window',
          (tester) async {
        _size(tester, entry.value, 1000);
        await AppHarness(role: UserRole.admin).pump(tester);
        final routes = [
          for (final s in AdminSection.values)
            if (s.action == AdminNavAction.go) s.route,
        ];
        expect(routes.length, greaterThan(15));
        for (final route in routes) {
          goTo(tester, route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$route at ${entry.key}');
        }
      });
    }
  });

  group('customer and driver layouts are unchanged', () {
    for (final role in [UserRole.customer, UserRole.driver]) {
      testWidgets('${role.name} content stays within 720 on a wide window',
          (tester) async {
        _size(tester, 1400);
        await AppHarness(role: role).pump(tester);
        expect(_pageWidth(tester), lessThanOrEqualTo(720));
        expect(find.byKey(const ValueKey('admin-bottom-nav')), findsNothing);
      });
    }

    testWidgets('an admin sign-in page is still narrow', (tester) async {
      // Signed out, the shell does not know an admin is coming: it stays capped.
      _size(tester, 1400);
      final harness = AppHarness(role: UserRole.admin);
      harness.gateway.hasStoredSession = false;
      await harness.pump(tester);
      expect(_pageWidth(tester), lessThanOrEqualTo(720));
    });
  });
}
