import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/app/router/auth_redirect.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/features/auth/providers/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

String? _go(AuthStatus status, UserRole? role, String location) =>
    authRedirect(status: status, role: role, location: location);

void main() {
  group('while the session is being checked', () {
    for (final status in [AuthStatus.unknown, AuthStatus.connectionError]) {
      test('$status keeps everyone on the splash screen', () {
        expect(_go(status, null, AppRoutes.splash), isNull);
        expect(_go(status, null, AppRoutes.login), AppRoutes.splash);
        expect(_go(status, null, AppRoutes.customerHome), AppRoutes.splash);
        expect(_go(status, null, AppRoutes.driverHome), AppRoutes.splash);
      });
    }
  });

  group('signed out', () {
    test('may open only the login and register screens', () {
      for (final route in [
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.staffLogin,
        AppRoutes.driverLogin,
      ]) {
        expect(_go(AuthStatus.unauthenticated, null, route), isNull);
      }
    });
    test('is sent to login from everywhere else', () {
      for (final route in [
        AppRoutes.splash,
        AppRoutes.customerHome,
        AppRoutes.driverHome,
        AppRoutes.profile,
      ]) {
        expect(
          _go(AuthStatus.unauthenticated, null, route),
          AppRoutes.login,
          reason: route,
        );
      }
    });
  });

  group('customer', () {
    test('lands on the customer home from splash and login screens', () {
      for (final route in [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.staffLogin,
        AppRoutes.driverLogin,
      ]) {
        expect(
          _go(AuthStatus.authenticated, UserRole.customer, route),
          AppRoutes.customerHome,
        );
      }
    });
    test('cannot open the driver area', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.customer, AppRoutes.driverHome),
        AppRoutes.customerHome,
      );
    });
    test('can open home and profile', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.customer,
            AppRoutes.customerHome),
        isNull,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.customer, AppRoutes.profile),
        isNull,
      );
    });
  });

  group('onboarding', () {
    String? go(String location, {required bool seen, AuthStatus? status}) =>
        authRedirect(
          status: status ?? AuthStatus.unauthenticated,
          role: null,
          location: location,
          onboardingSeen: seen,
        );

    test('a first-time visitor is sent from login to the welcome screens', () {
      expect(go(AppRoutes.login, seen: false), AppRoutes.onboarding);
      expect(go(AppRoutes.onboarding, seen: false), isNull);
    });

    test('register and the staff logins stay reachable before it is seen', () {
      for (final route in [
        AppRoutes.register,
        AppRoutes.driverLogin,
        AppRoutes.adminLogin,
      ]) {
        expect(go(route, seen: false), isNull, reason: route);
      }
    });

    test('once seen, login is login again', () {
      expect(go(AppRoutes.login, seen: true), isNull);
      expect(go(AppRoutes.onboarding, seen: true), isNull);
    });

    test('a signed-in user never sees it', () {
      expect(
        authRedirect(
          status: AuthStatus.authenticated,
          role: UserRole.customer,
          location: AppRoutes.onboarding,
          onboardingSeen: false,
        ),
        AppRoutes.customerHome,
      );
    });

    test('while the session is checked only the splash is shown', () {
      expect(
        go(AppRoutes.onboarding, seen: false, status: AuthStatus.unknown),
        AppRoutes.splash,
      );
    });
  });

  group('driver', () {
    test('lands on the driver home and cannot open the customer area', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.login),
        AppRoutes.driverHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.staffLogin),
        AppRoutes.driverHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.customerHome),
        AppRoutes.driverHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.driverHome),
        isNull,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.profile),
        isNull,
      );
    });
  });

  group('admin', () {
    test('lands on the admin home and stays inside /admin', () {
      expect(homeFor(UserRole.admin), AppRoutes.adminHome);
      for (final route in [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.staffLogin,
        AppRoutes.adminLogin,
        AppRoutes.customerHome,
        AppRoutes.driverHome,
        AppRoutes.browseServices,
      ]) {
        expect(
          _go(AuthStatus.authenticated, UserRole.admin, route),
          AppRoutes.adminHome,
          reason: route,
        );
      }
      for (final route in [
        AppRoutes.adminHome,
        AppRoutes.adminServices,
        AppRoutes.adminService('abc'),
        AppRoutes.adminPackage('abc', AppRoutes.newItem),
        AppRoutes.adminAreas,
        AppRoutes.adminAvailability,
        AppRoutes.profile,
      ]) {
        expect(_go(AuthStatus.authenticated, UserRole.admin, route), isNull,
            reason: route);
      }
    });

    test('the admin sign-in screen is public', () {
      expect(
          _go(AuthStatus.unauthenticated, null, AppRoutes.adminLogin), isNull);
    });
  });

  group('area separation', () {
    final adminPages = [
      AppRoutes.adminHome,
      AppRoutes.adminServices,
      AppRoutes.adminServiceNew,
      AppRoutes.adminService('abc'),
      AppRoutes.adminServiceEdit('abc'),
      AppRoutes.adminCharge('abc', 'new'),
      AppRoutes.adminAreas,
      AppRoutes.adminAvailability,
      AppRoutes.adminBookings,
      AppRoutes.adminBooking('abc'),
      AppRoutes.adminDrivers,
      AppRoutes.adminDriverNew,
      AppRoutes.adminDriver('abc'),
    ];

    test('signed-out users are sent to login from every admin page', () {
      for (final route in adminPages) {
        expect(_go(AuthStatus.unauthenticated, null, route), AppRoutes.login,
            reason: route);
      }
    });

    test('customers and drivers cannot open any admin page', () {
      for (final route in adminPages) {
        expect(
          _go(AuthStatus.authenticated, UserRole.customer, route),
          AppRoutes.customerHome,
          reason: route,
        );
        expect(
          _go(AuthStatus.authenticated, UserRole.driver, route),
          AppRoutes.driverHome,
          reason: route,
        );
      }
    });

    test('customers can open the catalogue pages under /home', () {
      for (final route in [
        AppRoutes.browseServices,
        AppRoutes.serviceDetail('abc'),
      ]) {
        expect(_go(AuthStatus.authenticated, UserRole.customer, route), isNull,
            reason: route);
        expect(
          _go(AuthStatus.authenticated, UserRole.driver, route),
          AppRoutes.driverHome,
          reason: route,
        );
      }
    });

    test('only customers can open the booking pages', () {
      final pages = [
        AppRoutes.notifications,
        AppRoutes.bookAddress,
        AppRoutes.bookSchedule,
        AppRoutes.bookSummary,
        AppRoutes.bookings,
        AppRoutes.booking('abc'),
        AppRoutes.bookingEdit('abc'),
        AppRoutes.bookingPay('abc'),
      ];
      for (final route in pages) {
        expect(_go(AuthStatus.authenticated, UserRole.customer, route), isNull,
            reason: route);
        expect(_go(AuthStatus.authenticated, UserRole.driver, route),
            AppRoutes.driverHome,
            reason: route);
        expect(_go(AuthStatus.authenticated, UserRole.admin, route),
            AppRoutes.adminHome,
            reason: route);
        expect(_go(AuthStatus.unauthenticated, null, route), AppRoutes.login,
            reason: route);
      }
    });

    test('only drivers can open a driver booking', () {
      final route = AppRoutes.driverBooking('abc');
      expect(_go(AuthStatus.authenticated, UserRole.driver, route), isNull);
      expect(
        _go(AuthStatus.authenticated, UserRole.customer, route),
        AppRoutes.customerHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.admin, route),
        AppRoutes.adminHome,
      );
      expect(_go(AuthStatus.unauthenticated, null, route), AppRoutes.login);
    });

    test('a lookalike prefix does not count as inside an area', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, '/driver-login'),
        AppRoutes.driverHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.customer, '/homepage'),
        AppRoutes.customerHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.admin, '/administrator'),
        AppRoutes.adminHome,
      );
    });
  });

  group('support screen', () {
    test('every signed-in role may open it', () {
      for (final role in UserRole.values) {
        expect(
          _go(AuthStatus.authenticated, role, AppRoutes.support),
          isNull,
          reason: '$role',
        );
      }
    });

    test('signed-out users are sent to login', () {
      expect(
        _go(AuthStatus.unauthenticated, null, AppRoutes.support),
        AppRoutes.login,
      );
    });

    test('is not reachable while the session is being checked', () {
      expect(
        _go(AuthStatus.unknown, null, AppRoutes.support),
        AppRoutes.splash,
      );
    });

    test('a booking link carries the code in the query', () {
      expect(AppRoutes.supportForBooking('FF-000007'),
          '/support?booking=FF-000007');
    });
  });

  group('settings', () {
    test('every signed-in role may open settings and its pages', () {
      for (final role in UserRole.values) {
        for (final route in [
          AppRoutes.settings,
          AppRoutes.settingsPassword,
          AppRoutes.settingsAbout,
          AppRoutes.settingsPrivacy,
        ]) {
          expect(_go(AuthStatus.authenticated, role, route), isNull,
              reason: '$role $route');
        }
      }
    });

    test('only the administrator may open the garage details', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.admin, AppRoutes.settingsGarage),
        isNull,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.customer,
            AppRoutes.settingsGarage),
        AppRoutes.customerHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver,
            AppRoutes.settingsGarage),
        AppRoutes.driverHome,
      );
    });

    test('signed-out users are sent to login', () {
      expect(
        _go(AuthStatus.unauthenticated, null, AppRoutes.settings),
        AppRoutes.login,
      );
    });

    test('drivers keep their own pages and are kept off the others', () {
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.driverHistory),
        isNull,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver,
            AppRoutes.driverEarnings),
        isNull,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.customer,
            AppRoutes.driverEarnings),
        AppRoutes.customerHome,
      );
      expect(
        _go(AuthStatus.authenticated, UserRole.driver, AppRoutes.adminDrivers),
        AppRoutes.driverHome,
      );
    });

    test('payments, invoices, addresses and offers are for customers only', () {
      for (final path in [
        AppRoutes.paymentHistory,
        AppRoutes.invoices,
        AppRoutes.addresses,
        AppRoutes.offers,
      ]) {
        expect(_go(AuthStatus.authenticated, UserRole.customer, path), isNull,
            reason: path);
        expect(_go(AuthStatus.authenticated, UserRole.driver, path),
            AppRoutes.driverHome,
            reason: path);
        expect(_go(AuthStatus.authenticated, UserRole.admin, path),
            AppRoutes.adminHome,
            reason: path);
      }
    });

    test('the profile hub and FAQs stay open to every role', () {
      for (final role in [UserRole.customer, UserRole.driver, UserRole.admin]) {
        expect(_go(AuthStatus.authenticated, role, AppRoutes.profile), isNull);
        expect(_go(AuthStatus.authenticated, role, AppRoutes.faqs), isNull);
      }
    });
  });
}
