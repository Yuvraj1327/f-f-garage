import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/admin_management.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/repositories/admin_management_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/stub_api.dart';

Map<String, dynamic> _customer({Object? last = '2026-10-18T09:00:00+00:00'}) =>
    {
      'id': 'c1',
      'full_name': 'Asha Rao',
      'email': 'asha@example.com',
      'phone': '+919800000001',
      'is_active': true,
      'created_at': '2026-01-05T00:00:00+00:00',
      'bookings_count': 3,
      'completed_count': 2,
      'total_spent': '1500.00',
      'last_booking_at': last,
    };

Map<String, dynamic> _review({String status = 'published'}) => {
      'id': 'r1',
      'booking_id': 'b1',
      'booking_number': 7,
      'booking_code': 'FF-000007',
      'customer_id': 'c1',
      'customer_name': 'Asha Rao',
      'service_name': 'General Service',
      'package_name': 'Basic',
      'rating': 4,
      'comment': 'Nice',
      'status': status,
      'created_at': '2026-10-21T10:00:00+00:00',
      'moderated_at': null,
    };

void main() {
  group('models', () {
    test('a customer reads money, dates and a missing name', () {
      final c = AdminCustomer.fromJson(_customer());
      expect(c.totalSpent, 1500);
      expect(c.lastBookingAt, isNotNull);
      expect(c.displayName, 'Asha Rao');
      final none = AdminCustomer.fromJson({
        ..._customer(last: null),
        'full_name': null,
        'email': null,
      });
      expect(none.lastBookingAt, isNull);
      expect(none.displayName, '+919800000001');
    });

    test('a customer page without items is rejected', () {
      expect(
        () => AdminCustomerPage.fromJson({'items': 'x', 'total': 0}),
        throwsFormatException,
      );
    });

    test('a customer detail reads its bookings', () {
      final d = AdminCustomerDetail.fromJson({
        'customer': _customer(),
        'recent_bookings': [
          {
            'id': 'b1',
            'booking_code': 'FF-000001',
            'status': 'completed',
            'service_name': 'General Service',
            'package_name': 'Basic',
            'scheduled_date': '2026-10-20',
            'total_amount': '499.00',
          }
        ],
        'recent_limit': 10,
      });
      expect(d.recentBookings.single.status, BookingStatus.completed);
      expect(d.recentBookings.single.scheduledDate, DateTime(2026, 10, 20));
      expect(d.recentBookings.single.totalAmount, 499);
    });

    test('reviews read their status, and an unknown one is rejected', () {
      expect(AdminReview.fromJson(_review(status: 'hidden')).status,
          ReviewStatus.hidden);
      expect(() => AdminReview.fromJson(_review(status: 'deleted')),
          throwsFormatException);
    });

    test('a review summary fills every star', () {
      final s = ReviewSummary.fromJson({
        'total': 3,
        'published': 2,
        'hidden': 1,
        'average_rating': '4.50',
        'by_rating': {'5': 2, '1': 1},
      });
      expect(s.averageRating, 4.5);
      expect(s.byRating, {1: 1, 2: 0, 3: 0, 4: 0, 5: 2});
      expect(
        ReviewSummary.fromJson({
          'total': 0,
          'published': 0,
          'hidden': 0,
          'average_rating': null,
          'by_rating': <String, dynamic>{},
        }).averageRating,
        isNull,
      );
    });

    test('a booking review state has an optional review', () {
      final none =
          BookingReviewState.fromJson({'can_review': true, 'review': null});
      expect(none.canReview, isTrue);
      expect(none.review, isNull);
      final done = BookingReviewState.fromJson({
        'can_review': false,
        'review': {
          'id': 'r1',
          'booking_id': 'b1',
          'rating': 5,
          'comment': null,
          'status': 'published',
          'created_at': '2026-10-21T10:00:00+00:00',
        },
      });
      expect(done.review!.rating, 5);
      expect(done.review!.comment, isNull);
    });

    test('a revenue report reads totals and buckets', () {
      final r = RevenueReport.fromJson({
        'date_from': '2026-10-01',
        'date_to': '2026-10-02',
        'group': 'day',
        'timezone': 'Asia/Kolkata',
        'totals': {
          'collected': '500.00',
          'refunded': '100.00',
          'net': '400.00',
          'payments': 2,
          'refunds': 1,
        },
        'points': [
          {
            'bucket': '2026-10-01',
            'collected': '500.00',
            'refunded': '100.00',
            'net': '400.00',
            'payments': 2,
            'refunds': 1,
          },
          {
            'bucket': '2026-10-02',
            'collected': '0.00',
            'refunded': '0.00',
            'net': '0.00',
            'payments': 0,
            'refunds': 0,
          },
        ],
      });
      expect(r.net, 400);
      expect(r.hasActivity, isTrue);
      expect(r.points.first.bucket, DateTime(2026, 10, 1));
      expect(r.group, RevenueGroup.day);
    });

    test('a negative net is kept as is', () {
      final p = RevenuePoint.fromJson({
        'bucket': '2026-10-01',
        'collected': '0.00',
        'refunded': '300.00',
        'net': '-300.00',
        'payments': 0,
        'refunds': 1,
      });
      expect(p.net, -300);
    });

    test('a report must have rows matching its columns', () {
      final data = ReportData.fromJson({
        'kind': 'bookings',
        'title': 'Bookings report',
        'columns': [
          {'key': 'a', 'label': 'A'},
          {'key': 'b', 'label': 'B'},
        ],
        'rows': [
          ['1', ''],
        ],
        'total': 1,
        'truncated': false,
      });
      expect(data.rows.single, ['1', '']);
      expect(
        () => ReportData.fromJson({
          'title': 'x',
          'columns': [
            {'key': 'a', 'label': 'A'},
          ],
          'rows': [
            ['1', '2'],
          ],
          'total': 1,
          'truncated': false,
        }),
        throwsFormatException,
      );
    });
  });

  group('AdminManagementRepository', () {
    test('customers sends only the filters that are set', () async {
      final api = StubApi((_) => (
            200,
            {
              'items': [_customer()],
              'total': 1
            }
          ));
      final repo = AdminManagementRepository(api.client);
      await repo.customers();
      expect(api.last.path, '/admin/customers');
      expect(api.last.query, {'sort': 'newest', 'limit': 25, 'offset': 0});

      await repo.customers(
        query: '  asha ',
        active: false,
        hasBookings: true,
        sort: 'spent',
        offset: 25,
      );
      expect(api.last.query, {
        'q': 'asha',
        'active': false,
        'has_bookings': true,
        'sort': 'spent',
        'limit': 25,
        'offset': 25,
      });
    });

    test('a malformed answer is an invalid response, not a crash', () async {
      final api = StubApi((_) => (200, {'items': 'nope', 'total': 1}));
      await expectLater(
        AdminManagementRepository(api.client).customers(),
        throwsA(isA<ApiException>()
            .having((e) => e.type, 'type', ApiErrorType.invalidResponse)),
      );
    });

    test('a server error keeps its message', () async {
      final api = StubApi((_) => (403, {'detail': 'Admin access required'}));
      await expectLater(
        AdminManagementRepository(api.client).customer('c1'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Admin access required')),
      );
      expect(api.last.path, '/admin/customers/c1');
    });

    test('reviews and moderation use the review endpoints', () async {
      final api = StubApi((r) => r.method == 'PATCH'
          ? (200, {'id': 'r1', 'status': 'hidden'})
          : (
              200,
              {
                'items': [_review()],
                'total': 1
              }
            ));
      final repo = AdminManagementRepository(api.client);
      await repo.reviews(status: ReviewStatus.hidden, rating: 2, query: 'late');
      expect(api.last.path, '/admin/reviews');
      expect(api.last.query, {
        'status': 'hidden',
        'rating': 2,
        'q': 'late',
        'limit': 25,
        'offset': 0,
      });
      await repo.moderateReview('r1', ReviewStatus.hidden);
      expect(api.last.method, 'PATCH');
      expect(api.last.path, '/admin/reviews/r1');
      expect(api.last.body, {'status': 'hidden'});
    });

    test('revenue sends dates as calendar days and the grouping', () async {
      final api = StubApi((_) => (
            200,
            {
              'date_from': '2026-10-01',
              'date_to': '2026-10-31',
              'group': 'week',
              'timezone': 'Asia/Kolkata',
              'totals': {
                'collected': '0.00',
                'refunded': '0.00',
                'net': '0.00',
                'payments': 0,
                'refunds': 0,
              },
              'points': <Object>[],
            }
          ));
      final report = await AdminManagementRepository(api.client).revenue(
        from: DateTime(2026, 10, 1),
        to: DateTime(2026, 10, 31),
        group: RevenueGroup.week,
      );
      expect(api.last.path, '/admin/analytics/revenue');
      expect(api.last.query,
          {'from': '2026-10-01', 'to': '2026-10-31', 'group': 'week'});
      expect(report.group, RevenueGroup.week);
    });

    test('refunds send the search and dates', () async {
      final api = StubApi((_) =>
          (200, {'items': <Object>[], 'total': 0, 'total_amount': '0.00'}));
      await AdminManagementRepository(api.client).refunds(
        query: 'FF-000007',
        from: DateTime(2026, 10, 1),
      );
      expect(api.last.path, '/admin/refunds');
      expect(api.last.query, {
        'q': 'FF-000007',
        'from': '2026-10-01',
        'limit': 25,
        'offset': 0,
      });
    });

    test('a report preview and a CSV export use the report endpoints',
        () async {
      final api = StubApi((r) => r.path.endsWith('/export')
          ? (
              200,
              const RawText(
                '﻿Booking,Status\r\nFF-000001,completed\r\n',
                headers: {
                  'x-report-total': '9000',
                  'x-report-truncated': 'true',
                },
              )
            )
          : (
              200,
              {
                'title': 'Bookings report',
                'columns': [
                  {'key': 'a', 'label': 'Booking'},
                ],
                'rows': <Object>[],
                'total': 0,
                'truncated': false,
              }
            ));
      final repo = AdminManagementRepository(api.client);
      final from = DateTime(2026, 10, 1);
      final to = DateTime(2026, 10, 31);
      await repo.report(ReportKind.bookings, from: from, to: to);
      expect(api.last.path, '/admin/reports/bookings');
      expect(api.last.query, {'from': '2026-10-01', 'to': '2026-10-31'});

      final file =
          await repo.exportReport(ReportKind.payments, from: from, to: to);
      expect(api.last.path, '/admin/reports/payments/export');
      expect(file.total, 9000);
      expect(file.truncated, isTrue);
      // The spreadsheet byte-order mark is not part of what is pasted.
      expect(file.csv, 'Booking,Status\r\nFF-000001,completed\r\n');
    });

    test('an export without the total header is rejected', () async {
      final api = StubApi((_) => (200, const RawText('Booking\r\n')));
      await expectLater(
        AdminManagementRepository(api.client).exportReport(
          ReportKind.bookings,
          from: DateTime(2026, 10, 1),
          to: DateTime(2026, 10, 2),
        ),
        throwsA(isA<ApiException>()
            .having((e) => e.type, 'type', ApiErrorType.invalidResponse)),
      );
    });
  });

  group('ReviewRepository', () {
    test('reads the state and submits a trimmed comment', () async {
      final api = StubApi((r) => r.method == 'POST'
          ? (
              201,
              {
                'id': 'r1',
                'booking_id': 'b1',
                'rating': 5,
                'comment': 'Great',
                'status': 'published',
                'created_at': '2026-10-21T10:00:00+00:00',
              }
            )
          : (200, {'can_review': true, 'review': null}));
      final repo = ReviewRepository(api.client);
      expect((await repo.state('b1')).canReview, isTrue);
      expect(api.last.path, '/bookings/b1/review');

      final review = await repo.submit('b1', rating: 5, comment: '  Great  ');
      expect(api.last.method, 'POST');
      expect(api.last.body, {'rating': 5, 'comment': 'Great'});
      expect(review.rating, 5);

      await repo.submit('b1', rating: 3, comment: '   ');
      expect(api.last.body, {'rating': 3});
    });

    test('a conflict from the server is passed on', () async {
      final api = StubApi(
        (_) => (409, {'detail': 'This booking has already been reviewed'}),
      );
      await expectLater(
        ReviewRepository(api.client).submit('b1', rating: 4),
        throwsA(isA<ApiException>().having((e) => e.message, 'message',
            'This booking has already been reviewed')),
      );
    });
  });
}
