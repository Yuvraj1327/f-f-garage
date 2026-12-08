import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/admin_management.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/repositories/admin_management_repository.dart';

AdminCustomer customerRow({
  String id = 'c1',
  String? name = 'Asha Rao',
  String? email = 'asha@example.com',
  String? phone = '+919800000001',
  bool active = true,
  int bookings = 2,
  int completed = 1,
  double spent = 900,
  DateTime? lastBooking,
  DateTime? created,
}) =>
    AdminCustomer(
      id: id,
      fullName: name,
      email: email,
      phone: phone,
      isActive: active,
      createdAt: created ?? DateTime.utc(2026, 1, 5),
      bookingsCount: bookings,
      completedCount: completed,
      totalSpent: spent,
      lastBookingAt:
          bookings == 0 ? null : (lastBooking ?? DateTime.utc(2026, 10, 18, 9)),
    );

CustomerBookingBrief bookingBrief({
  String id = 'b1',
  String code = 'FF-000001',
  BookingStatus status = BookingStatus.completed,
  double total = 499,
}) =>
    CustomerBookingBrief(
      id: id,
      bookingCode: code,
      status: status,
      serviceName: 'General Service',
      packageName: 'Basic',
      scheduledDate: DateTime(2026, 10, 20),
      totalAmount: total,
    );

AdminReview reviewRow({
  String id = 'r1',
  int rating = 5,
  String? comment = 'Great service',
  ReviewStatus status = ReviewStatus.published,
  String bookingId = 'b1',
  String code = 'FF-000001',
  String? customer = 'Asha Rao',
  DateTime? at,
}) =>
    AdminReview(
      id: id,
      bookingId: bookingId,
      bookingCode: code,
      customerName: customer,
      serviceName: 'General Service',
      packageName: 'Basic',
      rating: rating,
      comment: comment,
      status: status,
      createdAt: at ?? DateTime.utc(2026, 10, 21, 10),
    );

AdminRefund refundRow({
  String id = 'rf1',
  double amount = 100,
  String bookingId = 'b1',
  String code = 'FF-000001',
  String? customer = 'Asha Rao',
  String? note = 'Customer cancelled',
  double paymentAmount = 500,
  double refundedOnPayment = 100,
  String coverage = 'partial',
  DateTime? at,
}) =>
    AdminRefund(
      id: id,
      bookingId: bookingId,
      bookingCode: code,
      customerName: customer,
      amount: amount,
      note: note,
      recordedByName: 'Admin User',
      createdAt: at ?? DateTime.utc(2026, 10, 21, 10),
      paymentAmount: paymentAmount,
      paymentMethod: 'upi',
      paymentReference: 'pay_ABC',
      refundedOnPayment: refundedOnPayment,
      coverage: coverage,
    );

/// A day with money: [collected] from [payments] successful payments and
/// [refunded] from [refunds] refunds.
class DayMoney {
  const DayMoney(this.date, this.collected,
      {this.refunded = 0, this.payments = 1, this.refunds = 0});

  final DateTime date;
  final double collected;
  final double refunded;
  final int payments;
  final int refunds;
}

/// The admin management server, in memory: the same filters, paging and
/// per-day / week / month grouping (empty buckets as zero) as the real one.
/// Set [error] to make every call fail.
class FakeAdminManagementRepository implements AdminManagementRepository {
  FakeAdminManagementRepository({
    List<AdminCustomer>? customers,
    List<AdminReview>? reviews,
    List<AdminRefund>? refunds,
    List<DayMoney>? money,
    Map<String, List<CustomerBookingBrief>>? customerBookings,
  })  : customerRows = customers ?? [],
        reviewRows = reviews ?? [],
        refundRows = refunds ?? [],
        moneyRows = money ?? [],
        bookingsOf = customerBookings ?? {};

  List<AdminCustomer> customerRows;
  List<AdminReview> reviewRows;
  List<AdminRefund> refundRows;
  List<DayMoney> moneyRows;
  Map<String, List<CustomerBookingBrief>> bookingsOf;

  /// Report rows per kind (already formatted like the server's).
  Map<ReportKind, ReportData> reports = {};
  String csv = 'Booking,Status\r\nFF-000001,completed\r\n';
  bool csvTruncated = false;
  ApiException? error;
  ApiException? moderateError;
  ApiException? exportError;

  final List<Map<String, Object?>> customerCalls = [];
  final List<Map<String, Object?>> reviewCalls = [];
  final List<Map<String, Object?>> revenueCalls = [];
  final List<Map<String, Object?>> refundCalls = [];
  final List<Map<String, Object?>> reportCalls = [];
  final List<({String id, ReviewStatus status})> moderated = [];
  final List<ReportKind> exported = [];

  void _check() {
    if (error != null) throw error!;
  }

  @override
  Future<AdminCustomerPage> customers({
    String? query,
    bool? active,
    bool? hasBookings,
    String sort = 'newest',
    int limit = 25,
    int offset = 0,
  }) async {
    customerCalls.add({
      'query': query,
      'active': active,
      'hasBookings': hasBookings,
      'sort': sort,
      'offset': offset,
    });
    _check();
    final needle = (query ?? '').trim().toLowerCase();
    final rows = customerRows
        .where((c) => active == null || c.isActive == active)
        .where(
            (c) => hasBookings == null || (c.bookingsCount > 0) == hasBookings)
        .where((c) =>
            needle.isEmpty ||
            (c.fullName ?? '').toLowerCase().contains(needle) ||
            (c.email ?? '').toLowerCase().contains(needle) ||
            (c.phone ?? '').contains(needle))
        .toList();
    switch (sort) {
      case 'name':
        rows.sort((a, b) => (a.fullName ?? '')
            .toLowerCase()
            .compareTo((b.fullName ?? '').toLowerCase()));
      case 'bookings':
        rows.sort((a, b) => b.bookingsCount.compareTo(a.bookingsCount));
      case 'spent':
        rows.sort((a, b) => b.totalSpent.compareTo(a.totalSpent));
      default:
        rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return AdminCustomerPage(
      items: rows.skip(offset).take(limit).toList(),
      total: rows.length,
    );
  }

  @override
  Future<AdminCustomerDetail> customer(String id) async {
    _check();
    final row = customerRows.where((c) => c.id == id);
    if (row.isEmpty) {
      throw const ApiException(
        type: ApiErrorType.notFound,
        message: 'Customer not found',
        statusCode: 404,
      );
    }
    return AdminCustomerDetail(
      customer: row.first,
      recentBookings: (bookingsOf[id] ?? const []).take(10).toList(),
      recentLimit: 10,
    );
  }

  @override
  Future<AdminReviewPage> reviews({
    ReviewStatus? status,
    int? rating,
    String? query,
    int limit = 25,
    int offset = 0,
  }) async {
    reviewCalls.add({
      'status': status,
      'rating': rating,
      'query': query,
      'offset': offset,
    });
    _check();
    final needle = (query ?? '').trim().toLowerCase();
    final rows = reviewRows
        .where((r) => status == null || r.status == status)
        .where((r) => rating == null || r.rating == rating)
        .where((r) =>
            needle.isEmpty ||
            (r.comment ?? '').toLowerCase().contains(needle) ||
            r.serviceName.toLowerCase().contains(needle) ||
            (r.customerName ?? '').toLowerCase().contains(needle))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return AdminReviewPage(
      items: rows.skip(offset).take(limit).toList(),
      total: rows.length,
    );
  }

  @override
  Future<ReviewSummary> reviewSummary() async {
    _check();
    final published =
        reviewRows.where((r) => r.status == ReviewStatus.published).toList();
    return ReviewSummary(
      total: reviewRows.length,
      published: published.length,
      hidden: reviewRows.length - published.length,
      averageRating: published.isEmpty
          ? null
          : published.fold<int>(0, (a, r) => a + r.rating) / published.length,
      byRating: {
        for (var star = 1; star <= 5; star++)
          star: reviewRows.where((r) => r.rating == star).length,
      },
    );
  }

  @override
  Future<void> moderateReview(String id, ReviewStatus status) async {
    moderated.add((id: id, status: status));
    if (moderateError != null) throw moderateError!;
    reviewRows = [
      for (final r in reviewRows) r.id == id ? r.withStatus(status) : r,
    ];
  }

  static DateTime _bucket(DateTime d, RevenueGroup group) {
    switch (group) {
      case RevenueGroup.day:
        return DateTime(d.year, d.month, d.day);
      case RevenueGroup.week:
        final day = DateTime(d.year, d.month, d.day);
        return day.subtract(Duration(days: day.weekday - 1));
      case RevenueGroup.month:
        return DateTime(d.year, d.month);
    }
  }

  static DateTime _next(DateTime d, RevenueGroup group) {
    switch (group) {
      case RevenueGroup.day:
        return DateTime(d.year, d.month, d.day + 1);
      case RevenueGroup.week:
        return DateTime(d.year, d.month, d.day + 7);
      case RevenueGroup.month:
        return DateTime(d.year, d.month + 1);
    }
  }

  @override
  Future<RevenueReport> revenue({
    required DateTime from,
    required DateTime to,
    required RevenueGroup group,
  }) async {
    revenueCalls.add({'from': from, 'to': to, 'group': group});
    _check();
    final inRange = moneyRows.where(
      (m) => !m.date.isBefore(from) && !m.date.isAfter(to),
    );
    final byBucket = <DateTime, List<DayMoney>>{};
    for (final m in inRange) {
      byBucket.putIfAbsent(_bucket(m.date, group), () => []).add(m);
    }
    final points = <RevenuePoint>[];
    for (var d = _bucket(from, group);
        !d.isAfter(_bucket(to, group));
        d = _next(d, group)) {
      final rows = byBucket[d] ?? const [];
      final collected = rows.fold<double>(0, (a, m) => a + m.collected);
      final refunded = rows.fold<double>(0, (a, m) => a + m.refunded);
      points.add(RevenuePoint(
        bucket: d,
        collected: collected,
        refunded: refunded,
        net: collected - refunded,
        payments: rows.fold<int>(0, (a, m) => a + m.payments),
        refunds: rows.fold<int>(0, (a, m) => a + m.refunds),
      ));
    }
    final collected = points.fold<double>(0, (a, p) => a + p.collected);
    final refunded = points.fold<double>(0, (a, p) => a + p.refunded);
    return RevenueReport(
      dateFrom: from,
      dateTo: to,
      group: group,
      collected: collected,
      refunded: refunded,
      net: collected - refunded,
      payments: points.fold<int>(0, (a, p) => a + p.payments),
      refunds: points.fold<int>(0, (a, p) => a + p.refunds),
      points: points,
    );
  }

  @override
  Future<AdminRefundPage> refunds({
    String? query,
    DateTime? from,
    DateTime? to,
    int limit = 25,
    int offset = 0,
  }) async {
    refundCalls.add({'query': query, 'from': from, 'to': to, 'offset': offset});
    _check();
    final needle = (query ?? '').trim().toLowerCase();
    final rows = refundRows
        .where((r) =>
            needle.isEmpty ||
            (r.customerName ?? '').toLowerCase().contains(needle) ||
            r.bookingCode.toLowerCase().contains(needle))
        .where((r) => from == null || !r.createdAt.isBefore(from))
        .where((r) =>
            to == null || r.createdAt.isBefore(to.add(const Duration(days: 1))))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return AdminRefundPage(
      items: rows.skip(offset).take(limit).toList(),
      total: rows.length,
      totalAmount: rows.fold<double>(0, (a, r) => a + r.amount),
    );
  }

  @override
  Future<ReportData> report(
    ReportKind kind, {
    required DateTime from,
    required DateTime to,
  }) async {
    reportCalls.add({'kind': kind, 'from': from, 'to': to});
    _check();
    return reports[kind] ??
        ReportData(
          title: '${kind.label} report',
          columns: const ['Booking', 'Status'],
          rows: const [],
          total: 0,
          truncated: false,
        );
  }

  @override
  Future<ReportExport> exportReport(
    ReportKind kind, {
    required DateTime from,
    required DateTime to,
  }) async {
    exported.add(kind);
    if (exportError != null) throw exportError!;
    _check();
    return ReportExport(
      csv: csv,
      total: reports[kind]?.total ?? 1,
      truncated: csvTruncated,
    );
  }
}

/// A customer's own reviews, in memory: only a completed booking without a
/// review can be rated, exactly like the server.
class FakeReviewRepository implements ReviewRepository {
  FakeReviewRepository({Set<String>? completed})
      : completed = completed ?? {'b1'};

  /// Bookings that are completed (and so may be reviewed).
  Set<String> completed;
  final Map<String, Review> reviews = {};
  ApiException? error;
  ApiException? submitError;
  final List<({String bookingId, int rating, String? comment})> submits = [];

  @override
  Future<BookingReviewState> state(String bookingId) async {
    if (error != null) throw error!;
    final review = reviews[bookingId];
    return BookingReviewState(
      canReview: completed.contains(bookingId) && review == null,
      review: review,
    );
  }

  @override
  Future<Review> submit(
    String bookingId, {
    required int rating,
    String? comment,
  }) async {
    submits.add((
      bookingId: bookingId,
      rating: rating,
      comment: comment?.trim().isEmpty ?? true ? null : comment!.trim()
    ));
    if (submitError != null) throw submitError!;
    final review = Review(
      id: 'rev-${reviews.length + 1}',
      bookingId: bookingId,
      rating: rating,
      comment: comment?.trim().isEmpty ?? true ? null : comment!.trim(),
      status: ReviewStatus.published,
      createdAt: DateTime.utc(2026, 10, 22),
    );
    reviews[bookingId] = review;
    return review;
  }
}
