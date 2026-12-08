import '../../core/constants/api_endpoints.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/admin_management.dart';
import '../models/json_reader.dart';

/// Customers, reviews, revenue, refunds and reports for administrators, and the
/// customer's own review of a booking. Throws [ApiException] only.
class AdminManagementRepository {
  AdminManagementRepository(this._client);

  final ApiClient _client;

  // ---- customers ---------------------------------------------------------------
  Future<AdminCustomerPage> customers({
    String? query,
    bool? active,
    bool? hasBookings,
    String sort = 'newest',
    int limit = 25,
    int offset = 0,
  }) async =>
      _parse(
        await _object(
          ApiEndpoints.adminCustomers,
          {
            if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
            if (active != null) 'active': active,
            if (hasBookings != null) 'has_bookings': hasBookings,
            'sort': sort,
            'limit': limit,
            'offset': offset,
          },
        ),
        AdminCustomerPage.fromJson,
      );

  Future<AdminCustomerDetail> customer(String id) async => _parse(
        await _object(ApiEndpoints.adminCustomer(id)),
        AdminCustomerDetail.fromJson,
      );

  // ---- reviews -----------------------------------------------------------------
  Future<AdminReviewPage> reviews({
    ReviewStatus? status,
    int? rating,
    String? query,
    int limit = 25,
    int offset = 0,
  }) async =>
      _parse(
        await _object(
          ApiEndpoints.adminReviews,
          {
            if (status != null) 'status': status.apiValue,
            if (rating != null) 'rating': rating,
            if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
            'limit': limit,
            'offset': offset,
          },
        ),
        AdminReviewPage.fromJson,
      );

  Future<ReviewSummary> reviewSummary() async => _parse(
        await _object(ApiEndpoints.adminReviewSummary),
        ReviewSummary.fromJson,
      );

  /// Publishes or hides a review.
  Future<void> moderateReview(String id, ReviewStatus status) async {
    await _client.patch(
      ApiEndpoints.adminReview(id),
      data: {'status': status.apiValue},
    );
  }

  // ---- analytics ---------------------------------------------------------------
  Future<RevenueReport> revenue({
    required DateTime from,
    required DateTime to,
    required RevenueGroup group,
  }) async =>
      _parse(
        await _object(
          ApiEndpoints.adminRevenue,
          {
            'from': formatApiDate(from),
            'to': formatApiDate(to),
            'group': group.apiValue,
          },
        ),
        RevenueReport.fromJson,
      );

  // ---- refunds -----------------------------------------------------------------
  Future<AdminRefundPage> refunds({
    String? query,
    DateTime? from,
    DateTime? to,
    int limit = 25,
    int offset = 0,
  }) async =>
      _parse(
        await _object(
          ApiEndpoints.adminRefunds,
          {
            if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
            if (from != null) 'from': formatApiDate(from),
            if (to != null) 'to': formatApiDate(to),
            'limit': limit,
            'offset': offset,
          },
        ),
        AdminRefundPage.fromJson,
      );

  // ---- reports -----------------------------------------------------------------
  Future<ReportData> report(
    ReportKind kind, {
    required DateTime from,
    required DateTime to,
  }) async =>
      _parse(
        await _object(
          ApiEndpoints.adminReport(kind.apiValue),
          {'from': formatApiDate(from), 'to': formatApiDate(to)},
        ),
        ReportData.fromJson,
      );

  /// The report as CSV text. The server limits it to 5,000 rows and says so.
  Future<ReportExport> exportReport(
    ReportKind kind, {
    required DateTime from,
    required DateTime to,
  }) async {
    final response = await _client.getText(
      ApiEndpoints.adminReportExport(kind.apiValue),
      queryParameters: {
        'from': formatApiDate(from),
        'to': formatApiDate(to),
      },
    );
    final total = int.tryParse(response.headers.value('x-report-total') ?? '');
    if (total == null || response.body.isEmpty) {
      throw ApiException.invalidResponse();
    }
    return ReportExport(
      // The byte-order mark is for spreadsheets opening the file, not for pasting.
      csv: response.body.startsWith('﻿')
          ? response.body.substring(1)
          : response.body,
      total: total,
      truncated: response.headers.value('x-report-truncated') == 'true',
    );
  }

  Future<Map<String, dynamic>> _object(
    String path, [
    Map<String, dynamic>? query,
  ]) async =>
      asJsonObject(await _client.get(path, queryParameters: query));

  T _parse<T>(
      Map<String, dynamic> json, T Function(Map<String, dynamic>) parse) {
    try {
      return parse(json);
    } on FormatException {
      throw ApiException.invalidResponse();
    }
  }
}

/// A customer rating their own completed booking.
class ReviewRepository {
  ReviewRepository(this._client);

  final ApiClient _client;

  Future<BookingReviewState> state(String bookingId) async {
    final json = asJsonObject(
      await _client.get(ApiEndpoints.bookingReview(bookingId)),
    );
    try {
      return BookingReviewState.fromJson(json);
    } on FormatException {
      throw ApiException.invalidResponse();
    }
  }

  Future<Review> submit(
    String bookingId, {
    required int rating,
    String? comment,
  }) async {
    final json = asJsonObject(
      await _client.post(
        ApiEndpoints.bookingReview(bookingId),
        data: {
          'rating': rating,
          if (comment != null && comment.trim().isNotEmpty)
            'comment': comment.trim(),
        },
      ),
    );
    try {
      return Review.fromJson(json);
    } on FormatException {
      throw ApiException.invalidResponse();
    }
  }
}
