import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes.dart';
import '../support/fakes_experience.dart';
import '../support/fakes_vehicles.dart';
import '../support/pump_app.dart';

void main() {
  group('customer navigation', () {
    testWidgets('five tabs fit a 320 px phone without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await AppHarness(role: UserRole.customer).pump(tester);

      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    });
  });

  group('home', () {
    testWidgets('shows no banner, offer or recommendation it has no data for',
        (tester) async {
      useTallScreen(tester, height: 3000);
      await AppHarness(role: UserRole.customer).pump(tester);

      expect(find.byKey(const ValueKey('banner-carousel')), findsNothing);
      expect(find.byKey(const ValueKey('offers-strip')), findsNothing);
      expect(find.text('Recently viewed'), findsNothing);
    });

    testWidgets('shows admin banners and available offers', (tester) async {
      useTallScreen(tester, height: 3000);
      final experience = FakeExperienceRepository()
        ..bannerList = [banner(title: 'Monsoon service offer')]
        ..couponList = [coupon(code: 'SAVE10')];
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);

      expect(find.byKey(const ValueKey('banner-carousel')), findsOneWidget);
      // The F&F picture comes first; admin banners follow it.
      await tester.drag(
        find.byKey(const ValueKey('banner-carousel')),
        const Offset(-600, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Monsoon service offer'), findsOneWidget);
      expect(find.text('Save More on Your Next Service!'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-offer-SAVE10')), findsOneWidget);
    });
  });

  group('profile hub', () {
    testWidgets('lists the account, garage, payments, help and legal rows',
        (tester) async {
      useTallScreen(tester, height: 3000);
      await AppHarness(role: UserRole.customer).pump(tester);
      await tester.tap(find.byKey(const ValueKey('nav-profile')));
      await tester.pumpAndSettle();

      for (final key in [
        'profile-edit',
        'profile-vehicles',
        'profile-payments',
        'profile-invoices',
        'profile-addresses',
        'profile-support',
        'profile-faqs',
        'profile-report',
        'profile-privacy',
        'profile-terms',
        'profile-refund',
        'profile-logout',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
    });
  });

  group('payment history and invoices', () {
    testWidgets('lists payments, and says so when there are none',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository();
      final harness =
          AppHarness(role: UserRole.customer, experience: experience);
      await harness.pump(tester);
      goTo(tester, AppRoutes.paymentHistory);
      await tester.pumpAndSettle();
      expect(find.textContaining('No payments'), findsOneWidget);

      experience.payments = [paymentItem()];
      goTo(tester, AppRoutes.bookings);
      await tester.pumpAndSettle();
      goTo(tester, AppRoutes.paymentHistory);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('payment-p1')), findsOneWidget);
      expect(find.textContaining('General Service'), findsWidgets);
    });

    testWidgets('a failed load shows the error', (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository()..error = networkError;
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.paymentHistory);
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('the invoices view groups a booking\'s payments',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository()
        ..payments = [
          paymentItem(),
          paymentItem(id: 'p2', kind: 'balance', amount: 399.2),
        ];
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.invoices);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('invoice-b1')), findsOneWidget);
      expect(find.text('Invoice FF-000001'), findsOneWidget);
    });
  });

  group('saved addresses', () {
    testWidgets('adds one, makes it default, and removes it after asking',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository();
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.addresses);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('add-address')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('address-label')), 'Home');
      await tester.enterText(
          find.byKey(const ValueKey('address-line')), '12 MG Road, Flat 4');
      await tester.enterText(
          find.byKey(const ValueKey('address-city')), 'Bhopal');
      await tester.enterText(
          find.byKey(const ValueKey('address-pincode')), '462001');
      await tester.tap(find.byKey(const ValueKey('address-save')));
      await tester.pumpAndSettle();

      expect(experience.addressList, hasLength(1));
      expect(experience.addressList.single.isDefault, isTrue,
          reason: 'the first address becomes the default');
      expect(find.text('Home'), findsWidgets);

      final id = experience.addressList.single.id;
      await tester.tap(find.byKey(ValueKey('address-menu-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Remove address?'), findsOneWidget);
      expect(experience.addressList, hasLength(1), reason: 'not yet');
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(experience.addressList, isEmpty);
    });

    testWidgets('an invalid PIN code is refused before any request',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository();
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.addresses);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('add-address')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('address-label')), 'Home');
      await tester.enterText(
          find.byKey(const ValueKey('address-line')), '12 MG Road');
      await tester.enterText(
          find.byKey(const ValueKey('address-city')), 'Bhopal');
      await tester.enterText(
          find.byKey(const ValueKey('address-pincode')), '12');
      await tester.tap(find.byKey(const ValueKey('address-save')));
      await tester.pumpAndSettle();
      expect(experience.addressList, isEmpty);
    });
  });

  group('maintenance reminders', () {
    testWidgets('marks a reminder done and offers to book a service',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository()
        ..reminderList = [reminder()];
      await AppHarness(
        role: UserRole.customer,
        experience: experience,
        vehicles: FakeVehicleRepository([vehicle()]),
      ).pump(tester);
      goTo(tester, AppRoutes.reminders);
      await tester.pumpAndSettle();

      expect(find.text('Engine oil change'), findsOneWidget);
      expect(find.byKey(const ValueKey('reminder-book-r1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reminder-done-r1')));
      await tester.pumpAndSettle();
      expect(experience.reminderList.single.completedAt, isNotNull);
      expect(find.text('Completed'), findsOneWidget);
    });

    testWidgets('the notify switch is saved', (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository()
        ..reminderList = [reminder()];
      await AppHarness(
        role: UserRole.customer,
        experience: experience,
        vehicles: FakeVehicleRepository([vehicle()]),
      ).pump(tester);
      goTo(tester, AppRoutes.reminders);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reminder-notify-r1')));
      await tester.pumpAndSettle();
      expect(experience.reminderList.single.notify, isFalse);
    });
  });

  group('my garage', () {
    testWidgets('marks the default vehicle', (tester) async {
      useTallScreen(tester);
      await AppHarness(
        role: UserRole.customer,
        vehicles: FakeVehicleRepository([
          vehicle(isDefault: true),
          vehicle(id: 'v2', registration: 'KA01XY9999', make: 'Honda'),
        ]),
      ).pump(tester);
      await tester.tap(find.byKey(const ValueKey('nav-garage')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('default-badge')), findsOneWidget);
    });

    testWidgets('a vehicle with no service history says so', (tester) async {
      useTallScreen(tester);
      await AppHarness(
        role: UserRole.customer,
        vehicles: FakeVehicleRepository([vehicle(isDefault: true)]),
      ).pump(tester);
      await tester.tap(find.byKey(const ValueKey('nav-garage')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('vehicle-history-v1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('No service'), findsWidgets);
    });
  });

  group('faqs', () {
    testWidgets('come from the server and replace the built-in answers',
        (tester) async {
      useTallScreen(tester);
      final experience = FakeExperienceRepository();
      await AppHarness(role: UserRole.customer, experience: experience)
          .pump(tester);
      goTo(tester, AppRoutes.faqs);
      await tester.pumpAndSettle();
      // Until the garage adds its own, the built-in how-to answers show.
      expect(find.text('How do I track my booking?'), findsOneWidget);

      experience.faqList = [
        faq(question: 'How do I pay?', answer: '20% now, 80% after service.'),
      ];
      goTo(tester, AppRoutes.bookings);
      await tester.pumpAndSettle();
      goTo(tester, AppRoutes.faqs);
      await tester.pumpAndSettle();
      expect(find.text('How do I pay?'), findsOneWidget);
      expect(find.text('How do I track my booking?'), findsNothing);
    });
  });
}
