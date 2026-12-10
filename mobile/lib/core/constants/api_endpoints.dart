/// Paths of the FastAPI backend, relative to `AppConfig.apiBaseUrl`
/// (which already ends in `/api/v1`). One constant per endpoint; feature phases
/// add theirs here.
abstract final class ApiEndpoints {
  static const String health = '/health';
  static const String myProfile = '/profiles/me';
  static const String myProfilePhoto = '/profiles/me/photo';

  // Customer-facing catalogue
  static const String catalogServices = '/catalog/services';
  static String catalogService(String id) => '/catalog/services/$id';
  static const String catalogCategories = '/catalog/categories';
  static const String pincodeCheck = '/service-areas/check';
  static const String availability = '/availability';

  // Admin: services, packages, extra charges
  static const String adminServices = '/admin/services';
  static String adminService(String id) => '/admin/services/$id';
  static String adminServicePackages(String serviceId) =>
      '/admin/services/$serviceId/packages';
  static String adminPackage(String id) => '/admin/packages/$id';
  static String adminServiceCharges(String serviceId) =>
      '/admin/services/$serviceId/extra-charges';
  static String adminCharge(String id) => '/admin/extra-charges/$id';
  static String adminServiceDuplicate(String id) =>
      '/admin/services/$id/duplicate';
  static const String adminCategories = '/admin/categories';
  static String adminCategory(String id) => '/admin/categories/$id';
  static const String adminCategoryOrder = '/admin/categories/order';
  static const String adminServiceImages = '/admin/service-images';

  // Admin: service areas
  static const String adminAreas = '/admin/service-areas';
  static String adminArea(String id) => '/admin/service-areas/$id';

  // Admin: availability
  static const String adminSlots = '/admin/availability/slots';
  static String adminSlot(String id) => '/admin/availability/slots/$id';
  static const String adminExceptions = '/admin/availability/exceptions';
  static String adminException(String id) =>
      '/admin/availability/exceptions/$id';

  // Address lookup (customers). The Google key stays on the server.
  static const String mapsGeocode = '/maps/geocode';
  static const String mapsReverse = '/maps/reverse';

  // Customer bookings
  static const String bookings = '/bookings';
  static const String bookingQuote = '/bookings/quote';
  static String booking(String id) => '/bookings/$id';
  static String cancelBooking(String id) => '/bookings/$id/cancel';

  // Payments
  static String bookingPayments(String bookingId) =>
      '/bookings/$bookingId/payments';
  static String payment(String id) => '/payments/$id';
  static String verifyPayment(String id) => '/payments/$id/verify';
  static String cancelPayment(String id) => '/payments/$id/cancel';

  // The bill, extra charge requests, coupons and refunds
  static String bookingBill(String id) => '/bookings/$id/bill';
  static String bookingExtras(String id) => '/bookings/$id/extras';
  static String approveExtra(String id, String extraId) =>
      '/bookings/$id/extras/$extraId/approve';
  static String declineExtra(String id, String extraId) =>
      '/bookings/$id/extras/$extraId/decline';
  static String driverBookingExtras(String id) => '/driver/bookings/$id/extras';
  static String driverWithdrawExtra(String id, String extraId) =>
      '/driver/bookings/$id/extras/$extraId/withdraw';
  static String adminBookingBill(String id) => '/admin/bookings/$id/bill';
  static String adminBookingExtras(String id) => '/admin/bookings/$id/extras';
  static String adminWithdrawExtra(String id, String extraId) =>
      '/admin/bookings/$id/extras/$extraId/withdraw';
  static const String adminCoupons = '/admin/coupons';
  static String adminCoupon(String id) => '/admin/coupons/$id';
  static String adminPaymentRefunds(String paymentId) =>
      '/admin/payments/$paymentId/refunds';

  // Admin: bookings, driver assignment, drivers
  static const String adminBookings = '/admin/bookings';
  static String adminBooking(String id) => '/admin/bookings/$id';
  static String adminBookingDriver(String id) => '/admin/bookings/$id/driver';
  static String adminBookingAssignments(String id) =>
      '/admin/bookings/$id/assignments';
  static const String adminDrivers = '/admin/drivers';
  static String adminDriver(String id) => '/admin/drivers/$id';
  static String adminDriverPassword(String id) => '/admin/drivers/$id/password';
  static String adminDriverBookings(String id) => '/admin/drivers/$id/bookings';

  // Driver: own bookings
  static const String driverBookings = '/driver/bookings';
  static String driverBooking(String id) => '/driver/bookings/$id';
  static String driverBookingStatus(String id) => '/driver/bookings/$id/status';

  // Customer: in-app notifications
  static const String notifications = '/notifications';
  static const String notificationsUnreadCount = '/notifications/unread-count';
  static const String notificationsRead = '/notifications/read';

  // Support: garage contact details (any signed-in role)
  static const String supportContact = '/support/contact';

  // Customer: saved two-wheelers
  static const String vehicles = '/vehicles';
  static String vehicle(String id) => '/vehicles/$id';

  // Customer app: banners, FAQs, addresses, reminders, coupons and histories
  static const String banners = '/banners';
  static const String faqs = '/support/faqs';
  static const String addresses = '/addresses';
  static String address(String id) => '/addresses/$id';
  static const String reminders = '/reminders';
  static String reminder(String id) => '/reminders/$id';
  static String reminderComplete(String id) => '/reminders/$id/complete';
  static String reminderReopen(String id) => '/reminders/$id/reopen';
  static const String availableCoupons = '/coupons';
  static const String paymentHistory = '/payments';
  static String vehicleHistory(String id) => '/vehicles/$id/history';

  // Admin: banners and FAQs
  static const String adminBanners = '/admin/banners';
  static String adminBanner(String id) => '/admin/banners/$id';
  static const String adminFaqs = '/admin/faqs';
  static String adminFaq(String id) => '/admin/faqs/$id';

  // Admin: every payment (search and filter)
  static const String adminPayments = '/admin/payments';

  // Admin: customers, reviews, analytics, refunds, reports, notifications
  static const String adminCustomers = '/admin/customers';
  static String adminCustomer(String id) => '/admin/customers/$id';
  static const String adminReviews = '/admin/reviews';
  static const String adminReviewSummary = '/admin/reviews/summary';
  static String adminReview(String id) => '/admin/reviews/$id';
  static const String adminRevenue = '/admin/analytics/revenue';
  static const String adminRefunds = '/admin/refunds';
  static String adminReport(String kind) => '/admin/reports/$kind';
  static String adminReportExport(String kind) => '/admin/reports/$kind/export';
  static const String adminNotifications = '/admin/notifications';
  static const String adminNotificationsUnreadCount =
      '/admin/notifications/unread-count';
  static const String adminNotificationsRead = '/admin/notifications/read';

  // Customer: rate a completed booking
  static String bookingReview(String id) => '/bookings/$id/review';

  // Admin: dashboard figures
  static const String adminDashboard = '/admin/dashboard';

  // Admin: the garage's own details (name, phone, email, ...)
  static const String adminGarageSettings = '/admin/garage-settings';
}
