import 'package:ff_garage/data/models/driver.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes_booking.dart';
import '../support/fakes_catalog.dart';
import '../support/fakes_vehicles.dart';
import '../support/pump_app.dart';

/// The customer screens follow the UI reference; on a small phone (360dp) none of
/// them may overflow, and the new pieces (upcoming booking, mechanic card,
/// progress steps, profile switch) must be there.
void main() {
  Future<void> small(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  AppHarness harness() => AppHarness(
        role: UserRole.customer,
        catalog: FakeCatalogRepository([service(), service(id: 's2', name: 'Brake Check')]),
        vehicles: FakeVehicleRepository([vehicle()]),
        bookingRepo: FakeBookingRepository(bookings: [
          booking(
            id: 'b1',
            number: 1,
            status: BookingStatus.inProgress,
            driver: const DriverSummary(name: 'Rohit Kumar', phone: '+919876543210'),
          ),
          booking(id: 'b2', number: 2, status: BookingStatus.completed),
        ]),
      );

  testWidgets('home shows the upcoming booking without overflowing',
      (tester) async {
    await small(tester);
    await harness().pump(tester);
    expect(find.byKey(const ValueKey('home-header')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('home-upcoming')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('home-upcoming')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bookings show the mechanic, progress steps and View Details',
      (tester) async {
    await small(tester);
    await harness().pump(tester);
    goTo(tester, '/home/bookings');
    await tester.pumpAndSettle();
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text('Assigned Mechanic'), findsOneWidget);
    expect(find.text('Rohit Kumar'), findsOneWidget);
    expect(find.text('In Service'), findsOneWidget);
    expect(find.byKey(const ValueKey('view-details-b1')), findsOneWidget);
    // Finished bookings have no progress steps or button.
    expect(find.byKey(const ValueKey('view-details-b2')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile and garage share the header and switch', (tester) async {
    await small(tester);
    await harness().pump(tester);
    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-profile')), findsOneWidget);
    expect(find.byKey(const ValueKey('page-garage')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('page-garage')));
    await tester.pumpAndSettle();
    expect(find.text('My Garage'), findsWidgets);
    expect(find.byKey(const ValueKey('add-vehicle')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('services list and the schedule step fit a small phone',
      (tester) async {
    await small(tester);
    await harness().pump(tester);
    await openServices(tester);
    expect(find.text('Our Services'), findsOneWidget);
    expect(find.byKey(const ValueKey('catalog-tabs')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
