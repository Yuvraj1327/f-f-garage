import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes.dart' show profileFor;
import '../support/fakes_notification.dart';
import '../support/pump_app.dart';

Future<AppHarness> _settings(
  WidgetTester tester,
  UserRole role, {
  double width = 800,
}) async {
  tester.view.physicalSize = Size(width, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final harness = AppHarness(
    role: role,
    profile: profileFor(role,
        fullName: 'Asha Rao',
        email: 'asha@example.com',
        phone: '+919812345678'),
  );
  await harness.pump(tester);
  goTo(tester, AppRoutes.settings);
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  for (final role in [UserRole.customer, UserRole.admin]) {
    group('${role.name} settings', () {
      testWidgets('shows who you are: name, email, mobile and role',
          (tester) async {
        await _settings(tester, role);
        expect(find.text('Asha Rao'), findsWidgets);
        expect(find.text('asha@example.com'), findsWidgets);
        expect(find.byKey(const ValueKey('settings-phone')), findsOneWidget);
        expect(find.text('+919812345678'), findsOneWidget);
        expect(find.text(role == UserRole.admin ? 'Administrator' : 'Customer'),
            findsOneWidget);
        // The role is display-only: nothing in settings changes it.
        expect(find.textContaining('Change role'), findsNothing);
      });

      testWidgets('has every basic setting', (tester) async {
        await _settings(tester, role);
        for (final key in [
          'settings-profile', // edit profile
          'settings-password', // change password
          'theme-light',
          'theme-dark',
          'pref-badge', // notification preferences
          'pref-auto-refresh',
          'settings-help',
          'settings-about',
          'settings-privacy',
          'settings-terms',
          'settings-logout',
        ]) {
          expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
        }
        expect(find.text('Terms & Conditions'), findsOneWidget);
      });

      testWidgets('Terms & Conditions, Privacy and About open their pages',
          (tester) async {
        await _settings(tester, role);
        await tapKey(tester, 'settings-terms');
        expect(find.text('Terms and Conditions'), findsWidgets);
        goTo(tester, AppRoutes.settings);
        await tester.pumpAndSettle();

        await tapKey(tester, 'settings-privacy');
        expect(find.text('Privacy Policy'), findsWidgets);
        goTo(tester, AppRoutes.settings);
        await tester.pumpAndSettle();

        await tapKey(tester, 'settings-about');
        expect(find.text('About App'), findsWidgets);
      });

      testWidgets('Change password and Help & Support open', (tester) async {
        await _settings(tester, role);
        await tapKey(tester, 'settings-password');
        expect(find.text('Change password'), findsWidgets);
        goTo(tester, AppRoutes.settings);
        await tester.pumpAndSettle();
        await tapKey(tester, 'settings-help');
        expect(find.byKey(const ValueKey('settings-help')), findsNothing);
      });

      testWidgets('notification preferences can be switched', (tester) async {
        await _settings(tester, role);
        bool on(String key) =>
            tester.widget<SwitchListTile>(find.byKey(ValueKey(key))).value;
        final before = on('pref-badge');
        await tapKey(tester, 'pref-badge');
        expect(on('pref-badge'), !before);
        await tapKey(tester, 'pref-badge');
        expect(on('pref-badge'), before);
      });

      testWidgets('the theme can be switched to dark and back', (tester) async {
        await _settings(tester, role);
        ThemeMode mode() =>
            tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
        await tapKey(tester, 'theme-dark');
        expect(mode(), ThemeMode.dark);
        await tapKey(tester, 'theme-light');
        expect(mode(), ThemeMode.light);
      });

      testWidgets('Logout asks first and signs out', (tester) async {
        final harness = await _settings(tester, role);
        await tapKey(tester, 'settings-logout');
        expect(find.text('Sign out?'), findsOneWidget);
        await tapText(tester, 'Cancel');
        expect(harness.gateway.hasSession, isTrue);

        await tapKey(tester, 'settings-logout');
        await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
        await tester.pumpAndSettle();
        expect(harness.gateway.hasSession, isFalse);
      });

      testWidgets('fits a small phone without overflow', (tester) async {
        await _settings(tester, role, width: 320);
        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey('profile-photo')), findsOneWidget);
      });
    });
  }

  testWidgets('the customer edit screen shows email and role as read-only',
      (tester) async {
    await _settings(tester, UserRole.customer);
    goTo(tester, AppRoutes.profileEdit);
    await tester.pumpAndSettle();
    expect(find.text('asha@example.com'), findsWidgets);
    expect(find.text('Customer'), findsWidgets);
    // Only name and mobile are editable fields.
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('the admin Unread badge switch really hides the bell count',
      (tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final harness = AppHarness(
      role: UserRole.admin,
      adminNotifications: FakeNotificationRepository(items: [
        notification(id: 'n1', title: 'New booking paid'),
        notification(id: 'n2', title: 'New review'),
      ]),
    );
    await harness.pump(tester);
    goTo(tester, AppRoutes.settings);
    await tester.pumpAndSettle();

    Finder count() => find.descendant(
          of: find.byKey(const ValueKey('admin-notifications-bell')),
          matching: find.text('2'),
        );
    expect(count(), findsOneWidget);
    await tapKey(tester, 'pref-badge');
    expect(count(), findsNothing);
    await tapKey(tester, 'pref-badge');
    expect(count(), findsOneWidget);
  });

  testWidgets('a driver gets no notification preferences', (tester) async {
    await _settings(tester, UserRole.driver);
    expect(find.byKey(const ValueKey('pref-badge')), findsNothing);
  });
}
