import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes.dart';
import '../support/pump_app.dart';

void _size(WidgetTester tester, double width, [double height = 1200]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

AppHarness _admin({
  String? fullName = 'Asha Verma',
  String? phone = '+919812345678',
}) =>
    AppHarness(
      role: UserRole.admin,
      profile: profileFor(
        UserRole.admin,
        fullName: fullName,
        email: 'asha@ffgarage.in',
        phone: phone,
        createdAt: DateTime.utc(2026, 3, 14, 9),
      ),
    );

Future<void> _open(WidgetTester tester, AppHarness harness) async {
  await harness.pump(tester);
  await tapKey(tester, 'admin-tab-more');
  await tapKey(tester, 'more-profile');
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  group('what it shows', () {
    testWidgets("is the signed-in admin's own account", (tester) async {
      _size(tester, 400);
      await _open(tester, _admin());

      expect(_text(tester, 'admin-profile-name'), 'Asha Verma');
      expect(_text(tester, 'admin-profile-email'), 'asha@ffgarage.in');
      expect(_text(tester, 'admin-profile-phone'), '+919812345678');
      expect(_text(tester, 'admin-profile-role'), 'Administrator');
      expect(_text(tester, 'admin-profile-status'), 'Active');
      expect(_text(tester, 'admin-profile-since'), 'Sat, 14 Mar 2026');
      expect(find.text('Administrator'), findsWidgets);
      // Nothing about other accounts leaks in.
      expect(find.text('Test User'), findsNothing);
      expect(find.text('user@example.com'), findsNothing);
    });

    testWidgets('prefills the edit form from the account', (tester) async {
      _size(tester, 400);
      await _open(tester, _admin());
      expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('admin-profile-name-field')))
            .controller!
            .text,
        'Asha Verma',
      );
      expect(
        tester
            .widget<TextFormField>(
                find.byKey(const ValueKey('admin-profile-phone-field')))
            .controller!
            .text,
        '9812345678',
      );
    });

    testWidgets('shows a dash for details the account does not have',
        (tester) async {
      _size(tester, 400);
      await _open(tester, _admin(phone: null));
      expect(_text(tester, 'admin-profile-phone'), '-');
    });
  });

  group('editing', () {
    testWidgets('saves a new name and shows it everywhere', (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);

      await tester.enterText(
          find.byKey(const ValueKey('admin-profile-name-field')), 'Asha  Rao');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      // Only what changed is sent.
      expect(harness.profileRepo.lastFullName, 'Asha Rao');
      expect(harness.profileRepo.lastPhone, isNull);
      expect(find.text('Profile updated.'), findsOneWidget);
      expect(_text(tester, 'admin-profile-name'), 'Asha Rao');
      expect(_text(tester, 'admin-profile-email'), 'asha@ffgarage.in');
    });

    testWidgets('saves a new mobile number', (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);
      await tester.enterText(
          find.byKey(const ValueKey('admin-profile-phone-field')),
          '98 7654 3210');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(harness.profileRepo.lastPhone, '+919876543210');
      expect(harness.profileRepo.lastFullName, isNull);
      expect(_text(tester, 'admin-profile-phone'), '+919876543210');
    });

    testWidgets('refuses an invalid name or number without calling the server',
        (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);
      await tester.enterText(
          find.byKey(const ValueKey('admin-profile-name-field')), '');
      await tester.enterText(
          find.byKey(const ValueKey('admin-profile-phone-field')), '123');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(harness.profileRepo.lastFullName, isNull);
      expect(harness.profileRepo.lastPhone, isNull);
      expect(find.text('Profile updated.'), findsNothing);
      expect(_text(tester, 'admin-profile-name'), 'Asha Verma');
    });

    testWidgets('does not pretend to save when nothing changed',
        (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing has changed.'), findsOneWidget);
      expect(find.text('Profile updated.'), findsNothing);
      expect(harness.profileRepo.lastFullName, isNull);
    });

    testWidgets('shows the server error and keeps the old details',
        (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);
      harness.profileRepo.error = const ApiException(
        type: ApiErrorType.validation,
        message: 'That number is already in use.',
        statusCode: 422,
      );
      await tester.enterText(
          find.byKey(const ValueKey('admin-profile-name-field')), 'Someone Else');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('That number is already in use.'), findsOneWidget);
      expect(find.text('Profile updated.'), findsNothing);
      expect(_text(tester, 'admin-profile-name'), 'Asha Verma');
    });
  });

  group('actions', () {
    testWidgets('Change password opens the password page', (tester) async {
      _size(tester, 400);
      await _open(tester, _admin());
      await tapKey(tester, 'admin-profile-password');
      expect(find.text('Change password'), findsWidgets);
      expect(find.text('Current password'), findsOneWidget);
    });

    testWidgets('Sign out asks first, then ends the session', (tester) async {
      _size(tester, 400);
      final harness = _admin();
      await _open(tester, harness);
      await tapKey(tester, 'admin-profile-signout');
      expect(find.text('Sign out?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(harness.gateway.hasSession, isTrue);
      expect(find.byKey(const ValueKey('admin-profile')), findsOneWidget);

      await tapKey(tester, 'admin-profile-signout');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
      await tester.pumpAndSettle();
      expect(harness.gateway.hasSession, isFalse);
      expect(find.byKey(const ValueKey('admin-profile')), findsNothing);
    });

    testWidgets('Back returns to the admin screen', (tester) async {
      _size(tester, 400);
      await _open(tester, _admin());
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Quick actions'), findsOneWidget);
    });
  });

  testWidgets('a customer still gets the customer profile', (tester) async {
    _size(tester, 400);
    await AppHarness(role: UserRole.customer).pump(tester);
    goTo(tester, AppRoutes.profile);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('admin-profile')), findsNothing);
  });
}
