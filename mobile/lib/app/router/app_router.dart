import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/place.dart';
import '../../features/admin/analytics/admin_analytics_screen.dart';
import '../../features/admin/areas/admin_areas_screen.dart';
import '../../features/admin/coupons/admin_coupons_screen.dart';
import '../../features/admin/availability/admin_availability_screen.dart';
import '../../features/admin/banners/admin_banners_screen.dart';
import '../../features/admin/payments/admin_payments_screen.dart';
import '../../features/admin/profile/admin_profile_screen.dart';
import '../../features/admin/bookings/admin_booking_detail_screen.dart';
import '../../features/admin/bookings/admin_bookings_screen.dart';
import '../../features/admin/catalog/admin_categories_screen.dart';
import '../../features/admin/catalog/admin_service_detail_screen.dart';
import '../../features/admin/catalog/admin_service_preview_screen.dart';
import '../../features/admin/catalog/admin_services_screen.dart';
import '../../features/admin/catalog/charge_form_screen.dart';
import '../../features/admin/catalog/package_form_screen.dart';
import '../../features/admin/catalog/service_form_screen.dart';
import '../../features/admin/customers/admin_customer_detail_screen.dart';
import '../../features/admin/customers/admin_customers_screen.dart';
import '../../features/admin/drivers/admin_driver_detail_screen.dart';
import '../../features/admin/drivers/admin_drivers_screen.dart';
import '../../features/admin/drivers/driver_create_screen.dart';
import '../../features/admin/notifications/admin_notifications_screen.dart';
import '../../features/admin/presentation/admin_home_screen.dart';
import '../../features/admin/refunds/admin_refunds_screen.dart';
import '../../features/admin/reports/admin_reports_screen.dart';
import '../../features/admin/reviews/admin_reviews_screen.dart';
import '../../features/auth/presentation/customer_login_screen.dart';
import '../../features/auth/presentation/staff_login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/providers/auth_controller.dart';
import '../../features/booking/presentation/booking_address_screen.dart';
import '../../features/booking/presentation/cart_screen.dart';
import '../../features/booking/presentation/checkout_screen.dart';
import '../../features/booking/presentation/booking_detail_screen.dart';
import '../../features/booking/presentation/booking_edit_screen.dart';
import '../../features/booking/presentation/booking_history_screen.dart';
import '../../features/booking/presentation/booking_schedule_screen.dart';
import '../../features/booking/presentation/booking_summary_screen.dart';
import '../../features/catalog/presentation/browse_services_screen.dart';
import '../../features/catalog/presentation/service_detail_screen.dart';
import '../../features/driver/presentation/driver_job_screen.dart';
import '../../features/experience/presentation/addresses_screen.dart';
import '../../features/experience/presentation/faq_list.dart';
import '../../features/experience/presentation/invoice_screen.dart';
import '../../features/experience/presentation/offers_screen.dart';
import '../../features/experience/presentation/payment_history_screen.dart';
import '../../features/experience/presentation/reminders_screen.dart';
import '../../features/experience/presentation/vehicle_history_screen.dart';
import '../../features/home/presentation/customer_home_screen.dart';
import '../../features/home/presentation/driver_home_screen.dart';
import '../../features/maps/location_picker_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/payment/presentation/payment_screen.dart';
import '../../features/driver/presentation/driver_history_screen.dart';
import '../../features/driver/presentation/driver_earnings_screen.dart';
import '../../data/models/enums.dart';
import '../../features/profile/presentation/customer_profile_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/change_password_screen.dart';
import '../../features/settings/presentation/garage_settings_screen.dart';
import '../../features/settings/presentation/legal_screens.dart';
import '../../features/settings/presentation/privacy_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/support/presentation/support_screen.dart';
import '../../features/vehicles/presentation/vehicle_form_screen.dart';
import '../../features/vehicles/presentation/vehicles_screen.dart';
import 'app_routes.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/onboarding/providers/onboarding_providers.dart';
import 'auth_redirect.dart';

/// Customers get the Profile hub; drivers and admins keep the plain profile page.
class _ProfileRoute extends ConsumerWidget {
  const _ProfileRoute();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role =
        ref.watch(authControllerProvider.select((s) => s.profile?.role));
    switch (role) {
      case UserRole.customer:
        return const CustomerProfileScreen();
      case UserRole.admin:
        return const AdminProfileScreen();
      case UserRole.driver:
      case null:
        return const ProfileScreen();
    }
  }
}

/// Re-runs the router's redirect whenever the auth state changes.
class _AuthRefresh extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// App-wide router. The redirect is driven by [authControllerProvider]; the
/// router itself is built once and never recreated on sign-in or sign-out.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.listen<AppAuthState>(authControllerProvider, (_, __) => refresh.notify());
  ref.listen<bool>(onboardingSeenProvider, (_, __) => refresh.notify());

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      return authRedirect(
        status: auth.status,
        role: auth.role,
        location: state.matchedLocation,
        onboardingSeen: ref.read(onboardingSeenProvider),
      );
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) => const CustomerLoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.staffLogin,
        name: 'staff-login',
        builder: (context, state) => const StaffLoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.driverLogin,
        redirect: (context, state) => AppRoutes.staffLogin,
      ),
      GoRoute(
        path: AppRoutes.adminLogin,
        redirect: (context, state) => AppRoutes.staffLogin,
      ),
      GoRoute(
        path: AppRoutes.customerHome,
        name: 'customer-home',
        builder: (context, state) => const CustomerHomeScreen(),
        routes: [
          GoRoute(
            path: 'services',
            name: 'browse-services',
            builder: (context, state) => BrowseServicesScreen(
              initialQuery: state.uri.queryParameters['q'] ?? '',
              initialTab: CatalogTab.values
                  .where((t) => t.apiValue == state.uri.queryParameters['tab'])
                  .firstOrNull,
            ),
            routes: [
              GoRoute(
                path: ':id',
                name: 'service-detail',
                builder: (context, state) =>
                    ServiceDetailScreen(serviceId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: 'pick-location',
            name: 'pick-location',
            builder: (context, state) => LocationPickerScreen(
              initial: state.extra is MapPoint ? state.extra as MapPoint : null,
            ),
          ),
          GoRoute(
            path: 'book-address',
            name: 'book-address',
            builder: (context, state) => BookingAddressScreen(
              pickOnly: state.uri.queryParameters['pick'] == '1',
            ),
          ),
          GoRoute(
            path: 'cart',
            name: 'cart',
            builder: (context, state) => const CartScreen(),
          ),
          GoRoute(
            path: 'checkout',
            name: 'checkout',
            builder: (context, state) => const CheckoutScreen(),
          ),
          GoRoute(
            path: 'book-schedule',
            name: 'book-schedule',
            builder: (context, state) => const BookingScheduleScreen(),
          ),
          GoRoute(
            path: 'book-summary',
            name: 'book-summary',
            builder: (context, state) => const BookingSummaryScreen(),
          ),
          GoRoute(
            path: 'vehicles',
            name: 'vehicles',
            builder: (context, state) => const VehiclesScreen(),
            routes: [
              // "new" is declared before ":id" so it is not read as an id.
              GoRoute(
                path: 'new',
                name: 'vehicle-new',
                builder: (context, state) => const VehicleFormScreen(),
              ),
              GoRoute(
                path: 'reminders',
                name: 'reminders',
                builder: (context, state) => const RemindersScreen(),
              ),
              GoRoute(
                path: ':id/history',
                name: 'vehicle-history',
                builder: (context, state) => VehicleHistoryScreen(
                  vehicleId: state.pathParameters['id']!,
                ),
              ),
              GoRoute(
                path: ':id/edit',
                name: 'vehicle-edit',
                builder: (context, state) => VehicleFormScreen(
                  vehicleId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'notifications',
            name: 'notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: 'bookings',
            name: 'bookings',
            builder: (context, state) => const BookingHistoryScreen(),
            routes: [
              GoRoute(
                path: ':id',
                name: 'booking',
                builder: (context, state) => BookingDetailScreen(
                  bookingId: state.pathParameters['id']!,
                  justCreated: state.uri.queryParameters['created'] == '1',
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    name: 'booking-edit',
                    builder: (context, state) => BookingEditScreen(
                      bookingId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'invoice',
                    name: 'booking-invoice',
                    builder: (context, state) => InvoiceScreen(
                      bookingId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'pay',
                    name: 'booking-pay',
                    builder: (context, state) => PaymentScreen(
                      bookingId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.adminHome,
        name: 'admin-home',
        builder: (context, state) => const AdminHomeScreen(),
        routes: [
          GoRoute(
            path: 'services',
            name: 'admin-services',
            builder: (context, state) => const AdminServicesScreen(),
            routes: [
              // "new" is declared before ":id" so it is not read as an id.
              GoRoute(
                path: 'new',
                name: 'admin-service-new',
                builder: (context, state) => const ServiceFormScreen(),
              ),
              GoRoute(
                path: 'categories',
                name: 'admin-categories',
                builder: (context, state) => const AdminCategoriesScreen(),
              ),
              GoRoute(
                path: ':id',
                name: 'admin-service',
                builder: (context, state) => AdminServiceDetailScreen(
                  serviceId: state.pathParameters['id']!,
                ),
                routes: [
                  GoRoute(
                    path: 'preview',
                    name: 'admin-service-preview',
                    builder: (context, state) => AdminServicePreviewScreen(
                      serviceId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'edit',
                    name: 'admin-service-edit',
                    builder: (context, state) => ServiceFormScreen(
                      serviceId: state.pathParameters['id']!,
                    ),
                  ),
                  GoRoute(
                    path: 'packages/:packageId',
                    name: 'admin-package',
                    builder: (context, state) => PackageFormScreen(
                      serviceId: state.pathParameters['id']!,
                      packageId: state.pathParameters['packageId']!,
                    ),
                  ),
                  GoRoute(
                    path: 'charges/:chargeId',
                    name: 'admin-charge',
                    builder: (context, state) => ChargeFormScreen(
                      serviceId: state.pathParameters['id']!,
                      chargeId: state.pathParameters['chargeId']!,
                      initialPackageId: state.uri.queryParameters['package'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'coupons',
            name: 'admin-coupons',
            builder: (context, state) => const AdminCouponsScreen(),
          ),
          GoRoute(
            path: 'areas',
            name: 'admin-areas',
            builder: (context, state) => const AdminAreasScreen(),
          ),
          GoRoute(
            path: 'availability',
            name: 'admin-availability',
            builder: (context, state) => const AdminAvailabilityScreen(),
          ),
          GoRoute(
            path: 'banners',
            name: 'admin-banners',
            builder: (context, state) => const AdminBannersScreen(),
          ),
          GoRoute(
            path: 'payments',
            name: 'admin-payments',
            builder: (context, state) => const AdminPaymentsScreen(),
          ),
          GoRoute(
            path: 'customers',
            name: 'admin-customers',
            builder: (context, state) => const AdminCustomersScreen(),
            routes: [
              GoRoute(
                path: ':id',
                name: 'admin-customer',
                builder: (context, state) => AdminCustomerDetailScreen(
                  customerId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'reviews',
            name: 'admin-reviews',
            builder: (context, state) => const AdminReviewsScreen(),
          ),
          GoRoute(
            path: 'analytics',
            name: 'admin-analytics',
            builder: (context, state) => const AdminAnalyticsScreen(),
          ),
          GoRoute(
            path: 'refunds',
            name: 'admin-refunds',
            builder: (context, state) => const AdminRefundsScreen(),
          ),
          GoRoute(
            path: 'reports',
            name: 'admin-reports',
            builder: (context, state) => const AdminReportsScreen(),
          ),
          GoRoute(
            path: 'notifications',
            name: 'admin-notifications',
            builder: (context, state) => const AdminNotificationsScreen(),
          ),
          GoRoute(
            path: 'bookings',
            name: 'admin-bookings',
            builder: (context, state) => const AdminBookingsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                name: 'admin-booking',
                builder: (context, state) => AdminBookingDetailScreen(
                  bookingId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'drivers',
            name: 'admin-drivers',
            builder: (context, state) => const AdminDriversScreen(),
            routes: [
              // "new" is declared before ":id" so it is not read as an id.
              GoRoute(
                path: 'new',
                name: 'admin-driver-new',
                builder: (context, state) => const DriverCreateScreen(),
              ),
              GoRoute(
                path: ':id',
                name: 'admin-driver',
                builder: (context, state) => AdminDriverDetailScreen(
                  driverId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.driverHome,
        name: 'driver-home',
        builder: (context, state) => const DriverHomeScreen(),
        routes: [
          GoRoute(
            path: 'history',
            name: 'driver-history',
            builder: (context, state) => const DriverHistoryScreen(),
          ),
          GoRoute(
            path: 'earnings',
            name: 'driver-earnings',
            builder: (context, state) => const DriverEarningsScreen(),
          ),
          GoRoute(
            path: 'bookings/:id',
            name: 'driver-booking',
            builder: (context, state) => DriverJobScreen(
              bookingId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: 'profile',
        builder: (context, state) => const _ProfileRoute(),
        routes: [
          GoRoute(
            path: 'edit',
            name: 'profile-edit',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: 'payments',
            name: 'payment-history',
            builder: (context, state) => PaymentHistoryScreen(
              initialInvoices: state.uri.queryParameters['view'] == 'invoices',
            ),
          ),
          GoRoute(
            path: 'addresses',
            name: 'addresses',
            builder: (context, state) => const AddressesScreen(),
          ),
          GoRoute(
            path: 'offers',
            name: 'offers',
            builder: (context, state) => const OffersScreen(),
          ),
          GoRoute(
            path: 'faqs',
            name: 'faqs',
            builder: (context, state) => const FaqScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'password',
            name: 'settings-password',
            builder: (context, state) => const ChangePasswordScreen(),
          ),
          GoRoute(
            path: 'about',
            name: 'settings-about',
            builder: (context, state) => const AboutScreen(),
          ),
          GoRoute(
            path: 'privacy',
            name: 'settings-privacy',
            builder: (context, state) => const PrivacyScreen(),
          ),
          GoRoute(
            path: 'terms',
            name: 'settings-terms',
            builder: (context, state) => const TermsScreen(),
          ),
          GoRoute(
            path: 'refund-policy',
            name: 'settings-refund-policy',
            builder: (context, state) => const RefundPolicyScreen(),
          ),
          GoRoute(
            path: 'garage',
            name: 'settings-garage',
            builder: (context, state) => const GarageSettingsScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.support,
        name: 'support',
        builder: (context, state) => SupportScreen(
          bookingCode: state.uri.queryParameters['booking'],
          reportIssue: state.uri.queryParameters['report'] == '1',
        ),
      ),
    ],
    errorBuilder: (context, state) => const Scaffold(
      body: Center(child: Text('Page not found')),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
