import 'enums.dart';
import 'json_reader.dart';

/// Customers, reviews, revenue analytics, refunds and reports as the admin
/// endpoints return them. Every parser throws [FormatException] on a malformed
/// answer; repositories turn that into `ApiException.invalidResponse()`.

// ---- customers ---------------------------------------------------------------

class AdminCustomer {
  const AdminCustomer({
    required this.id,
    required this.isActive,
    required this.createdAt,
    required this.bookingsCount,
    required this.completedCount,
    required this.totalSpent,
    this.fullName,
    this.email,
    this.phone,
    this.lastBookingAt,
  });

  factory AdminCustomer.fromJson(Map<String, dynamic> json) => AdminCustomer(
        id: JsonReader.string(json, 'id'),
        fullName: JsonReader.optionalString(json, 'full_name'),
        email: JsonReader.optionalString(json, 'email'),
        phone: JsonReader.optionalString(json, 'phone'),
        isActive: JsonReader.boolean(json, 'is_active'),
        createdAt: DateTime.parse(JsonReader.string(json, 'created_at')),
        bookingsCount: JsonReader.integer(json, 'bookings_count'),
        completedCount: JsonReader.integer(json, 'completed_count'),
        totalSpent: JsonReader.money(json, 'total_spent'),
        lastBookingAt:
            JsonReader.optionalString(json, 'last_booking_at') == null
                ? null
                : DateTime.parse(JsonReader.string(json, 'last_booking_at')),
      );

  final String id;
  final String? fullName;
  final String? email;
  final String? phone;
  final bool isActive;
  final DateTime createdAt;
  final int bookingsCount;
  final int completedCount;

  /// Successful payments minus recorded refunds.
  final double totalSpent;
  final DateTime? lastBookingAt;

  String get displayName {
    final name = fullName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return email ?? phone ?? 'Customer';
  }
}

class AdminCustomerPage {
  const AdminCustomerPage({required this.items, required this.total});

  factory AdminCustomerPage.fromJson(Map<String, dynamic> json) =>
      AdminCustomerPage(
        items: JsonReader.objectList(json, 'items', AdminCustomer.fromJson),
        total: JsonReader.integer(json, 'total'),
      );

  final List<AdminCustomer> items;
  final int total;
}

class CustomerBookingBrief {
  const CustomerBookingBrief({
    required this.id,
    required this.bookingCode,
    required this.status,
    required this.serviceName,
    required this.packageName,
    required this.scheduledDate,
    required this.totalAmount,
  });

  factory CustomerBookingBrief.fromJson(Map<String, dynamic> json) =>
      CustomerBookingBrief(
        id: JsonReader.string(json, 'id'),
        bookingCode: JsonReader.string(json, 'booking_code'),
        status: BookingStatus.fromApiValue(JsonReader.string(json, 'status')),
        serviceName: JsonReader.string(json, 'service_name'),
        packageName: JsonReader.string(json, 'package_name'),
        scheduledDate: JsonReader.date(json, 'scheduled_date'),
        totalAmount: JsonReader.money(json, 'total_amount'),
      );

  final String id;
  final String bookingCode;
  final BookingStatus status;
  final String serviceName;
  final String packageName;
  final DateTime scheduledDate;
  final double totalAmount;
}

class AdminCustomerDetail {
  const AdminCustomerDetail({
    required this.customer,
    required this.recentBookings,
    required this.recentLimit,
  });

  factory AdminCustomerDetail.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'];
    if (customer is! Map<String, dynamic>) {
      throw const FormatException('customer must be an object');
    }
    return AdminCustomerDetail(
      customer: AdminCustomer.fromJson(customer),
      recentBookings: JsonReader.objectList(
        json,
        'recent_bookings',
        CustomerBookingBrief.fromJson,
      ),
      recentLimit: JsonReader.integer(json, 'recent_limit'),
    );
  }

  final AdminCustomer customer;

  /// The newest bookings; `customer.bookingsCount` is the true total.
  final List<CustomerBookingBrief> recentBookings;
  final int recentLimit;
}

// ---- reviews ---------------------------------------------------------------------

enum ReviewStatus {
  published('published', 'Published'),
  hidden('hidden', 'Hidden');

  const ReviewStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ReviewStatus fromApiValue(String raw) => values.firstWhere(
        (s) => s.apiValue == raw,
        orElse: () => throw FormatException('Unknown review status "$raw"'),
      );
}

/// A customer's own review of one of their bookings.
class Review {
  const Review({
    required this.id,
    required this.bookingId,
    required this.rating,
    required this.status,
    required this.createdAt,
    this.comment,
  });

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: JsonReader.string(json, 'id'),
        bookingId: JsonReader.string(json, 'booking_id'),
        rating: JsonReader.integer(json, 'rating'),
        comment: JsonReader.optionalString(json, 'comment'),
        status: ReviewStatus.fromApiValue(JsonReader.string(json, 'status')),
        createdAt: DateTime.parse(JsonReader.string(json, 'created_at')),
      );

  final String id;
  final String bookingId;
  final int rating;
  final String? comment;
  final ReviewStatus status;
  final DateTime createdAt;
}

/// Whether the customer may rate a booking, and what they already wrote.
class BookingReviewState {
  const BookingReviewState({required this.canReview, this.review});

  factory BookingReviewState.fromJson(Map<String, dynamic> json) {
    final review = json['review'];
    return BookingReviewState(
      canReview: JsonReader.boolean(json, 'can_review'),
      review: review == null
          ? null
          : review is Map<String, dynamic>
              ? Review.fromJson(review)
              : throw const FormatException('review must be an object'),
    );
  }

  final bool canReview;
  final Review? review;
}

class AdminReview {
  const AdminReview({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.serviceName,
    required this.packageName,
    required this.rating,
    required this.status,
    required this.createdAt,
    this.customerName,
    this.comment,
    this.moderatedAt,
  });

  factory AdminReview.fromJson(Map<String, dynamic> json) => AdminReview(
        id: JsonReader.string(json, 'id'),
        bookingId: JsonReader.string(json, 'booking_id'),
        bookingCode: JsonReader.string(json, 'booking_code'),
        customerName: JsonReader.optionalString(json, 'customer_name'),
        serviceName: JsonReader.string(json, 'service_name'),
        packageName: JsonReader.string(json, 'package_name'),
        rating: JsonReader.integer(json, 'rating'),
        comment: JsonReader.optionalString(json, 'comment'),
        status: ReviewStatus.fromApiValue(JsonReader.string(json, 'status')),
        createdAt: DateTime.parse(JsonReader.string(json, 'created_at')),
        moderatedAt: JsonReader.optionalString(json, 'moderated_at') == null
            ? null
            : DateTime.parse(JsonReader.string(json, 'moderated_at')),
      );

  final String id;
  final String bookingId;
  final String bookingCode;
  final String? customerName;
  final String serviceName;
  final String packageName;
  final int rating;
  final String? comment;
  final ReviewStatus status;
  final DateTime createdAt;
  final DateTime? moderatedAt;

  AdminReview withStatus(ReviewStatus next) => AdminReview(
        id: id,
        bookingId: bookingId,
        bookingCode: bookingCode,
        customerName: customerName,
        serviceName: serviceName,
        packageName: packageName,
        rating: rating,
        comment: comment,
        status: next,
        createdAt: createdAt,
        moderatedAt: DateTime.now(),
      );
}

class AdminReviewPage {
  const AdminReviewPage({required this.items, required this.total});

  factory AdminReviewPage.fromJson(Map<String, dynamic> json) =>
      AdminReviewPage(
        items: JsonReader.objectList(json, 'items', AdminReview.fromJson),
        total: JsonReader.integer(json, 'total'),
      );

  final List<AdminReview> items;
  final int total;
}

class ReviewSummary {
  const ReviewSummary({
    required this.total,
    required this.published,
    required this.hidden,
    required this.byRating,
    this.averageRating,
  });

  factory ReviewSummary.fromJson(Map<String, dynamic> json) {
    final raw = json['by_rating'];
    if (raw is! Map) throw const FormatException('by_rating must be an object');
    return ReviewSummary(
      total: JsonReader.integer(json, 'total'),
      published: JsonReader.integer(json, 'published'),
      hidden: JsonReader.integer(json, 'hidden'),
      averageRating: JsonReader.optionalMoney(json, 'average_rating'),
      byRating: {
        for (var star = 1; star <= 5; star++)
          star: raw['$star'] is int ? raw['$star'] as int : 0,
      },
    );
  }

  final int total;
  final int published;
  final int hidden;

  /// Of the published reviews; null when there are none.
  final double? averageRating;
  final Map<int, int> byRating;
}

// ---- revenue analytics -----------------------------------------------------------

enum RevenueGroup {
  day('day', 'Daily'),
  week('week', 'Weekly'),
  month('month', 'Monthly');

  const RevenueGroup(this.apiValue, this.label);

  final String apiValue;
  final String label;
}

class RevenuePoint {
  const RevenuePoint({
    required this.bucket,
    required this.collected,
    required this.refunded,
    required this.net,
    required this.payments,
    required this.refunds,
  });

  factory RevenuePoint.fromJson(Map<String, dynamic> json) => RevenuePoint(
        bucket: JsonReader.date(json, 'bucket'),
        collected: JsonReader.money(json, 'collected'),
        refunded: JsonReader.money(json, 'refunded'),
        net: JsonReader.money(json, 'net'),
        payments: JsonReader.integer(json, 'payments'),
        refunds: JsonReader.integer(json, 'refunds'),
      );

  /// First day of the day / week (Monday) / month.
  final DateTime bucket;
  final double collected;
  final double refunded;
  final double net;
  final int payments;
  final int refunds;
}

class RevenueReport {
  const RevenueReport({
    required this.dateFrom,
    required this.dateTo,
    required this.group,
    required this.collected,
    required this.refunded,
    required this.net,
    required this.payments,
    required this.refunds,
    required this.points,
  });

  factory RevenueReport.fromJson(Map<String, dynamic> json) {
    final totals = json['totals'];
    if (totals is! Map<String, dynamic>) {
      throw const FormatException('totals must be an object');
    }
    final group = JsonReader.string(json, 'group');
    return RevenueReport(
      dateFrom: JsonReader.date(json, 'date_from'),
      dateTo: JsonReader.date(json, 'date_to'),
      group: RevenueGroup.values.firstWhere(
        (g) => g.apiValue == group,
        orElse: () => throw FormatException('Unknown group "$group"'),
      ),
      collected: JsonReader.money(totals, 'collected'),
      refunded: JsonReader.money(totals, 'refunded'),
      net: JsonReader.money(totals, 'net'),
      payments: JsonReader.integer(totals, 'payments'),
      refunds: JsonReader.integer(totals, 'refunds'),
      points: JsonReader.objectList(json, 'points', RevenuePoint.fromJson),
    );
  }

  final DateTime dateFrom;
  final DateTime dateTo;
  final RevenueGroup group;
  final double collected;
  final double refunded;
  final double net;
  final int payments;
  final int refunds;

  /// Every bucket in the range, oldest first (empty ones are zero).
  final List<RevenuePoint> points;

  bool get hasActivity => payments > 0 || refunds > 0;
}

// ---- refunds ---------------------------------------------------------------------

class AdminRefund {
  const AdminRefund({
    required this.id,
    required this.bookingId,
    required this.bookingCode,
    required this.amount,
    required this.createdAt,
    required this.paymentAmount,
    required this.refundedOnPayment,
    required this.coverage,
    this.customerName,
    this.note,
    this.recordedByName,
    this.paymentMethod,
    this.paymentReference,
  });

  factory AdminRefund.fromJson(Map<String, dynamic> json) => AdminRefund(
        id: JsonReader.string(json, 'id'),
        bookingId: JsonReader.string(json, 'booking_id'),
        bookingCode: JsonReader.string(json, 'booking_code'),
        customerName: JsonReader.optionalString(json, 'customer_name'),
        amount: JsonReader.money(json, 'amount'),
        note: JsonReader.optionalString(json, 'note'),
        recordedByName: JsonReader.optionalString(json, 'recorded_by_name'),
        createdAt: DateTime.parse(JsonReader.string(json, 'created_at')),
        paymentAmount: JsonReader.money(json, 'payment_amount'),
        paymentMethod: JsonReader.optionalString(json, 'payment_method'),
        paymentReference: JsonReader.optionalString(json, 'payment_reference'),
        refundedOnPayment: JsonReader.money(json, 'refunded_on_payment'),
        coverage: JsonReader.string(json, 'coverage'),
      );

  final String id;
  final String bookingId;
  final String bookingCode;
  final String? customerName;
  final double amount;
  final String? note;
  final String? recordedByName;
  final DateTime createdAt;
  final double paymentAmount;
  final String? paymentMethod;
  final String? paymentReference;

  /// Everything refunded on the same payment so far.
  final double refundedOnPayment;

  /// "full" when the payment is refunded in full, else "partial".
  final String coverage;

  bool get isFull => coverage == 'full';
}

class AdminRefundPage {
  const AdminRefundPage({
    required this.items,
    required this.total,
    required this.totalAmount,
  });

  factory AdminRefundPage.fromJson(Map<String, dynamic> json) =>
      AdminRefundPage(
        items: JsonReader.objectList(json, 'items', AdminRefund.fromJson),
        total: JsonReader.integer(json, 'total'),
        totalAmount: JsonReader.money(json, 'total_amount'),
      );

  final List<AdminRefund> items;
  final int total;

  /// Of every refund matching the filters, not just this page.
  final double totalAmount;
}

// ---- reports ---------------------------------------------------------------------

enum ReportKind {
  bookings('bookings', 'Bookings', 'Every booking scheduled in the range'),
  payments('payments', 'Revenue', 'Every payment created in the range'),
  drivers('drivers', 'Driver performance', 'Jobs per driver in the range');

  const ReportKind(this.apiValue, this.label, this.description);

  final String apiValue;
  final String label;
  final String description;
}

class ReportData {
  const ReportData({
    required this.title,
    required this.columns,
    required this.rows,
    required this.total,
    required this.truncated,
  });

  factory ReportData.fromJson(Map<String, dynamic> json) {
    final columns = json['columns'];
    final rows = json['rows'];
    if (columns is! List || rows is! List) {
      throw const FormatException('columns and rows must be lists');
    }
    final labels = [
      for (final c in columns)
        if (c is Map && c['label'] is String)
          c['label'] as String
        else
          throw const FormatException('column must have a label'),
    ];
    final cells = [
      for (final row in rows)
        if (row is List && row.length == labels.length)
          [for (final cell in row) cell is String ? cell : '$cell']
        else
          throw const FormatException('row does not match the columns'),
    ];
    return ReportData(
      title: JsonReader.string(json, 'title'),
      columns: labels,
      rows: cells,
      total: JsonReader.integer(json, 'total'),
      truncated: JsonReader.boolean(json, 'truncated'),
    );
  }

  final String title;
  final List<String> columns;

  /// One list of formatted text cells per row, in column order.
  final List<List<String>> rows;

  /// Rows the range really has (the preview shows the first few).
  final int total;
  final bool truncated;
}

/// A CSV file the server built, ready to hand over.
class ReportExport {
  const ReportExport({
    required this.csv,
    required this.total,
    required this.truncated,
  });

  final String csv;
  final int total;
  final bool truncated;
}
