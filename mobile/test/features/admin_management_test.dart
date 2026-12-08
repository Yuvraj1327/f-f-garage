import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/admin_management.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes_admin_management.dart';
import '../support/fakes_notification.dart';
import '../support/pump_app.dart';

void _size(WidgetTester tester, double width, [double height = 1000]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<AppHarness> _open(
  WidgetTester tester,
  String route, {
  FakeAdminManagementRepository? management,
  FakeNotificationRepository? adminNotifications,
  double width = 400,
  double height = 1000,
}) async {
  _size(tester, width, height);
  final harness = AppHarness(
    role: UserRole.admin,
    management: management,
    adminNotifications: adminNotifications,
  );
  await harness.pump(tester);
  goTo(tester, route);
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey(key)), text);
  // The search waits for a pause in typing before asking the server.
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

/// Taps a pill in a row that scrolls sideways: back to the start, then forward
/// until the pill is fully on screen.
Future<void> _pill(WidgetTester tester, String listKey, String key) async {
  final list = find.byKey(ValueKey(listKey));
  await tester.drag(list, const Offset(2000, 0));
  await tester.pumpAndSettle();
  final width = tester.view.physicalSize.width;
  for (var i = 0; i < 20; i++) {
    final item = find.byKey(ValueKey(key));
    if (item.evaluate().isNotEmpty && tester.getTopRight(item).dx <= width) {
      break;
    }
    await tester.drag(list, const Offset(-120, 0));
    await tester.pumpAndSettle();
  }
  await tapKey(tester, key);
}

const _offline = ApiException(
  type: ApiErrorType.network,
  message: 'No internet connection.',
);

void main() {
  group('customers', () {
    testWidgets('lists customers with their bookings and spend',
        (tester) async {
      final repo = FakeAdminManagementRepository(customers: [
        customerRow(id: 'c1', name: 'Asha Rao', bookings: 3, spent: 1500),
        customerRow(
            id: 'c2', name: 'Bimal Das', bookings: 0, spent: 0, active: false),
      ]);
      await _open(tester, AppRoutes.adminCustomers, management: repo);

      expect(find.text('2 customers'), findsOneWidget);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text('3 bookings  ·  ₹1500 spent'), findsOneWidget);
      expect(find.text('No bookings yet'), findsOneWidget);
      // A disabled account is marked, in words, on its own card.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('customer-c2')),
          matching: find.text('Disabled'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('customer-c1')),
          matching: find.text('Disabled'),
        ),
        findsNothing,
      );
      expect(find.text('asha@example.com  ·  +919800000001'), findsNWidgets(2));
    });

    testWidgets('searches by name, email or phone', (tester) async {
      final repo = FakeAdminManagementRepository(customers: [
        customerRow(id: 'c1', name: 'Asha Rao'),
        customerRow(id: 'c2', name: 'Bimal Das', email: 'b@example.com'),
      ]);
      await _open(tester, AppRoutes.adminCustomers, management: repo);

      await _type(tester, 'customers-search', 'bimal');
      expect(repo.customerCalls.last['query'], 'bimal');
      expect(find.text('Bimal Das'), findsOneWidget);
      expect(find.text('Asha Rao'), findsNothing);
      expect(find.text('1 customer'), findsOneWidget);

      await _type(tester, 'customers-search', 'zzz');
      expect(find.text('No customers match.'), findsOneWidget);
    });

    testWidgets('filters and sorts', (tester) async {
      final repo = FakeAdminManagementRepository(customers: [
        customerRow(id: 'c1', name: 'Asha Rao', bookings: 5, spent: 100),
        customerRow(id: 'c2', name: 'Bimal Das', bookings: 1, spent: 900),
        customerRow(id: 'c3', name: 'Chitra', bookings: 0, spent: 0),
      ]);
      await _open(tester, AppRoutes.adminCustomers, management: repo);

      await _pill(tester, 'customer-filters', 'customer-filter-never');
      expect(repo.customerCalls.last['hasBookings'], isFalse);
      expect(find.text('Chitra'), findsOneWidget);
      expect(find.text('Asha Rao'), findsNothing);

      await _pill(tester, 'customer-filters', 'customer-filter-booked');
      expect(repo.customerCalls.last['hasBookings'], isTrue);

      await _pill(tester, 'customer-filters', 'customer-filter-all');
      await tapKey(tester, 'customers-sort');
      await tapKey(tester, 'sort-spent');
      expect(repo.customerCalls.last['sort'], 'spent');
      final names = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .where((t) => ['Asha Rao', 'Bimal Das', 'Chitra'].contains(t))
          .toList();
      expect(names, ['Bimal Das', 'Asha Rao', 'Chitra']);
    });

    testWidgets('has an empty state and an error with Retry', (tester) async {
      final repo = FakeAdminManagementRepository()..error = _offline;
      await _open(tester, AppRoutes.adminCustomers, management: repo);
      expect(find.text('No internet connection.'), findsOneWidget);
      repo.error = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No customers yet'), findsOneWidget);
    });

    testWidgets('loads more customers a page at a time', (tester) async {
      final repo = FakeAdminManagementRepository(customers: [
        for (var i = 0; i < 30; i++)
          customerRow(
              id: 'c$i', name: 'Person ${i.toString().padLeft(2, '0')}'),
      ]);
      await _open(tester, AppRoutes.adminCustomers,
          management: repo, height: 8000);
      expect(find.text('30 customers'), findsOneWidget);
      expect(find.textContaining('Person'), findsNWidgets(25));
      await tapKey(tester, 'customers-load-more');
      expect(repo.customerCalls.last['offset'], 25);
      expect(find.byKey(const ValueKey('customers-load-more')), findsNothing);
      expect(find.textContaining('Person'), findsNWidgets(30));
    });

    testWidgets('opens one customer with contact, spend and bookings',
        (tester) async {
      final repo = FakeAdminManagementRepository(
        customers: [
          customerRow(
              id: 'c1',
              name: 'Asha Rao',
              bookings: 12,
              completed: 9,
              spent: 4200),
        ],
        customerBookings: {
          'c1': [
            bookingBrief(id: 'b1', code: 'FF-000001'),
            bookingBrief(
                id: 'b2', code: 'FF-000002', status: BookingStatus.cancelled),
          ],
        },
      );
      await _open(tester, AppRoutes.adminCustomers, management: repo);
      await tapKey(tester, 'customer-c1');

      expect(find.byKey(const ValueKey('customer-detail')), findsOneWidget);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text('asha@example.com'), findsOneWidget);
      expect(find.text('+919800000001'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
                find.byKey(const ValueKey('customer-figure-bookings')))
            .data,
        '12',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('customer-figure-spent')))
            .data,
        '₹4200',
      );
      expect(find.textContaining('FF-000001'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      // Only two of twelve bookings come back, and it says so.
      expect(find.text('Showing the latest 2 of 12 bookings.'), findsOneWidget);
    });

    testWidgets('a customer with no bookings says so', (tester) async {
      final repo = FakeAdminManagementRepository(
        customers: [customerRow(id: 'c9', bookings: 0, spent: 0)],
      );
      await _open(tester, AppRoutes.adminCustomer('c9'), management: repo);
      expect(
          find.byKey(const ValueKey('customer-no-bookings')), findsOneWidget);
      expect(find.text('Never'), findsOneWidget);
    });

    testWidgets('an unknown customer is an error with Retry', (tester) async {
      await _open(tester, AppRoutes.adminCustomer('nobody'));
      expect(find.text('Customer not found'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('reviews', () {
    testWidgets('shows the average, the star counts and the reviews',
        (tester) async {
      final repo = FakeAdminManagementRepository(reviews: [
        reviewRow(id: 'r1', rating: 5, comment: 'Spotless'),
        reviewRow(id: 'r2', rating: 3, comment: null, code: 'FF-000002'),
        reviewRow(
            id: 'r3', rating: 1, status: ReviewStatus.hidden, comment: 'Rude'),
      ]);
      await _open(tester, AppRoutes.adminReviews, management: repo);

      // The average counts the two published reviews only.
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('reviews-average'))).data,
        '4.0',
      );
      expect(find.text('2 published · 1 hidden'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('reviews-stars-5'))).data,
        '1',
      );
      expect(find.text('3 reviews'), findsOneWidget);
      expect(find.text('Spotless'), findsOneWidget);
      expect(find.text('No comment'), findsOneWidget);
      expect(find.text('Hidden'), findsWidgets);
    });

    testWidgets('filters by status and by rating', (tester) async {
      final repo = FakeAdminManagementRepository(reviews: [
        reviewRow(id: 'r1', rating: 5, comment: 'Spotless'),
        reviewRow(
            id: 'r2', rating: 2, status: ReviewStatus.hidden, comment: 'Late'),
      ]);
      await _open(tester, AppRoutes.adminReviews, management: repo);

      await _pill(tester, 'review-filters', 'review-status-hidden');
      expect(repo.reviewCalls.last['status'], ReviewStatus.hidden);
      expect(find.text('Late'), findsOneWidget);
      expect(find.text('Spotless'), findsNothing);

      await _pill(tester, 'review-filters', 'review-status-all');
      await _pill(tester, 'review-filters', 'review-rating');
      await tester.tap(find.text('5 stars').last);
      await tester.pumpAndSettle();
      expect(repo.reviewCalls.last['rating'], 5);
      expect(find.text('Spotless'), findsOneWidget);
      expect(find.text('Late'), findsNothing);

      await _type(tester, 'reviews-search', 'nothing like this');
      expect(find.text('No reviews match.'), findsOneWidget);
    });

    testWidgets('hiding asks first, then updates the review and the average',
        (tester) async {
      final repo = FakeAdminManagementRepository(reviews: [
        reviewRow(id: 'r1', rating: 5, comment: 'Spotless'),
        reviewRow(id: 'r2', rating: 1, comment: 'Awful', code: 'FF-000002'),
      ]);
      await _open(tester, AppRoutes.adminReviews, management: repo);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('reviews-average'))).data,
        '3.0',
      );

      await tapKey(tester, 'review-hide-r2');
      expect(find.text('Hide this review?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.moderated, isEmpty);

      await tapKey(tester, 'review-hide-r2');
      await tester.tap(find.widgetWithText(FilledButton, 'Hide'));
      await tester.pumpAndSettle();
      expect(repo.moderated.single, (id: 'r2', status: ReviewStatus.hidden));
      expect(find.byKey(const ValueKey('review-publish-r2')), findsOneWidget);
      expect(find.byKey(const ValueKey('review-hide-r2')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('reviews-average'))).data,
        '5.0',
      );

      await tapKey(tester, 'review-publish-r2');
      expect(repo.moderated.last, (id: 'r2', status: ReviewStatus.published));
      expect(find.byKey(const ValueKey('review-hide-r2')), findsOneWidget);
    });

    testWidgets('a failed moderation says so and changes nothing',
        (tester) async {
      final repo = FakeAdminManagementRepository(
        reviews: [reviewRow(id: 'r1', rating: 4)],
      )..moderateError = _offline;
      await _open(tester, AppRoutes.adminReviews, management: repo);
      await tapKey(tester, 'review-hide-r1');
      await tester.tap(find.widgetWithText(FilledButton, 'Hide'));
      await tester.pumpAndSettle();
      expect(find.text('No internet connection.'), findsOneWidget);
      expect(find.byKey(const ValueKey('review-hide-r1')), findsOneWidget);
    });

    testWidgets('has an empty state and an error', (tester) async {
      final repo = FakeAdminManagementRepository();
      await _open(tester, AppRoutes.adminReviews, management: repo);
      expect(find.textContaining('No reviews yet'), findsOneWidget);
      expect(find.text('-'), findsWidgets); // no average without reviews

      repo.error = _offline;
      goTo(tester, AppRoutes.adminCustomers);
      await tester.pumpAndSettle();
      goTo(tester, AppRoutes.adminReviews);
      await tester.pumpAndSettle();
      expect(find.text('No internet connection.'), findsWidgets);
    });
  });

  group('revenue analytics', () {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);

    testWidgets('totals, chart and breakdown come from the server',
        (tester) async {
      final repo = FakeAdminManagementRepository(money: [
        DayMoney(day, 1000, payments: 2),
        DayMoney(day.subtract(const Duration(days: 3)), 500,
            refunded: 100, payments: 1, refunds: 1),
      ]);
      await _open(tester, AppRoutes.adminAnalytics, management: repo);

      String text(String key) =>
          tester.widget<Text>(find.byKey(ValueKey(key))).data!;
      expect(text('analytics-collected'), '₹1500');
      expect(text('analytics-refunded'), '₹100');
      expect(text('analytics-net'), '₹1400');
      expect(find.text('3 payments'), findsOneWidget);
      expect(find.text('1 refund'), findsOneWidget);
      expect(find.byKey(const ValueKey('revenue-chart')), findsOneWidget);
      // Last 30 days, by day, ending today: asked of the server as such.
      final call = repo.revenueCalls.last;
      expect(call['group'], RevenueGroup.day);
      expect((call['to'] as DateTime), day);
      expect(
          (call['to'] as DateTime).difference(call['from'] as DateTime).inDays,
          29);
      // Only days with money are listed.
      expect(find.byKey(const ValueKey('analytics-breakdown')), findsOneWidget);
      expect(find.text('-₹100 refunded'), findsOneWidget);
    });

    testWidgets('switches between daily, weekly and monthly', (tester) async {
      final repo = FakeAdminManagementRepository(money: [
        DayMoney(day, 250),
      ]);
      await _open(tester, AppRoutes.adminAnalytics, management: repo);

      await tapKey(tester, 'group-week');
      expect(repo.revenueCalls.last['group'], RevenueGroup.week);
      expect(find.textContaining('Week of'), findsWidgets);

      await tapKey(tester, 'group-month');
      expect(repo.revenueCalls.last['group'], RevenueGroup.month);
      expect(find.text('Monthly revenue'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('analytics-collected')))
            .data,
        '₹250',
      );
    });

    testWidgets('changes the date range', (tester) async {
      final repo = FakeAdminManagementRepository();
      await _open(tester, AppRoutes.adminAnalytics, management: repo);
      await _pill(tester, 'range-pills', 'range-last7');
      var call = repo.revenueCalls.last;
      expect(
          (call['to'] as DateTime).difference(call['from'] as DateTime).inDays,
          6);
      await _pill(tester, 'range-pills', 'range-last90');
      call = repo.revenueCalls.last;
      expect(
          (call['to'] as DateTime).difference(call['from'] as DateTime).inDays,
          89);
    });

    testWidgets('a period without money says so instead of drawing a chart',
        (tester) async {
      await _open(tester, AppRoutes.adminAnalytics);
      expect(find.byKey(const ValueKey('analytics-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('revenue-chart')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('analytics-net'))).data,
        '₹0',
      );
    });

    testWidgets('shows an error with Retry', (tester) async {
      final repo = FakeAdminManagementRepository()..error = _offline;
      await _open(tester, AppRoutes.adminAnalytics, management: repo);
      expect(find.text('No internet connection.'), findsOneWidget);
      repo.error = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('analytics-empty')), findsOneWidget);
    });

    testWidgets('fits a phone and a desktop window', (tester) async {
      final repo = FakeAdminManagementRepository(money: [
        for (var i = 0; i < 30; i++)
          DayMoney(day.subtract(Duration(days: i)), 100.0 * (i + 1)),
      ]);
      await _open(tester, AppRoutes.adminAnalytics,
          management: repo, width: 320);
      expect(tester.takeException(), isNull);
      await _open(tester, AppRoutes.adminAnalytics,
          management: repo, width: 1400, height: 900);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('revenue-chart')), findsOneWidget);
    });
  });

  group('refunds', () {
    testWidgets('lists refunds with booking, payment and the total',
        (tester) async {
      final repo = FakeAdminManagementRepository(refunds: [
        refundRow(id: 'rf1', amount: 100, code: 'FF-000007'),
        refundRow(
          id: 'rf2',
          amount: 500,
          code: 'FF-000009',
          customer: 'Bimal Das',
          paymentAmount: 500,
          refundedOnPayment: 500,
          coverage: 'full',
          at: DateTime.utc(2026, 10, 22),
        ),
      ]);
      await _open(tester, AppRoutes.adminRefunds, management: repo);

      expect(find.text('2 refunds  ·  ₹600 refunded'), findsOneWidget);
      expect(find.text('FF-000009  ·  Bimal Das'), findsOneWidget);
      expect(find.text('Fully refunded'), findsOneWidget);
      expect(find.text('Partly refunded'), findsOneWidget);
      expect(find.text('Reason: Customer cancelled'), findsNWidgets(2));
      expect(find.textContaining('Ref pay_ABC'), findsNWidgets(2));
      expect(find.textContaining('by Admin User'), findsNWidgets(2));
    });

    testWidgets('searches and keeps the total honest', (tester) async {
      final repo = FakeAdminManagementRepository(refunds: [
        refundRow(id: 'rf1', amount: 100, customer: 'Asha Rao'),
        refundRow(id: 'rf2', amount: 500, customer: 'Bimal Das'),
      ]);
      await _open(tester, AppRoutes.adminRefunds, management: repo);
      await _type(tester, 'refunds-search', 'bimal');
      expect(repo.refundCalls.last['query'], 'bimal');
      expect(find.text('1 refund  ·  ₹500 refunded'), findsOneWidget);
      expect(find.byKey(const ValueKey('refund-rf1')), findsNothing);

      await _type(tester, 'refunds-search', 'nobody');
      expect(find.text('No refunds match.'), findsOneWidget);
    });

    testWidgets('has an empty state that explains where refunds come from',
        (tester) async {
      await _open(tester, AppRoutes.adminRefunds);
      expect(find.textContaining('No refunds recorded yet'), findsOneWidget);
    });

    testWidgets('shows an error with Retry', (tester) async {
      final repo = FakeAdminManagementRepository()..error = _offline;
      await _open(tester, AppRoutes.adminRefunds, management: repo);
      expect(find.text('No internet connection.'), findsOneWidget);
      repo.error = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No refunds recorded yet'), findsOneWidget);
    });
  });

  group('reports', () {
    ReportData bookingsReport({bool truncated = false, int total = 2}) =>
        ReportData(
          title: 'Bookings report',
          columns: const ['Booking', 'Status', 'Customer'],
          rows: const [
            ['FF-000001', 'completed', 'Asha Rao'],
            ['FF-000002', 'cancelled', 'Bimal Das'],
          ],
          total: total,
          truncated: truncated,
        );

    testWidgets('previews the rows the server returns', (tester) async {
      final repo = FakeAdminManagementRepository()
        ..reports[ReportKind.bookings] = bookingsReport();
      await _open(tester, AppRoutes.adminReports, management: repo);

      expect(find.text('Bookings report  ·  2 rows'), findsOneWidget);
      expect(find.text('FF-000001'), findsOneWidget);
      expect(find.text('Bimal Das'), findsOneWidget);
      expect(find.text('Customer'), findsOneWidget);
      expect(repo.reportCalls.last['kind'], ReportKind.bookings);
    });

    testWidgets('switches report and range', (tester) async {
      final repo = FakeAdminManagementRepository()
        ..reports[ReportKind.drivers] = const ReportData(
          title: 'Driver performance report',
          columns: ['Driver', 'Jobs completed'],
          rows: [
            ['Ravi', '3'],
          ],
          total: 1,
          truncated: false,
        );
      await _open(tester, AppRoutes.adminReports, management: repo);
      await _pill(tester, 'report-kinds', 'report-kind-drivers');
      expect(repo.reportCalls.last['kind'], ReportKind.drivers);
      expect(find.text('Ravi'), findsOneWidget);
      expect(find.text('Driver performance report  ·  1 row'), findsOneWidget);

      await _pill(tester, 'range-pills', 'range-last7');
      final call = repo.reportCalls.last;
      expect(
          (call['to'] as DateTime).difference(call['from'] as DateTime).inDays,
          6);
    });

    testWidgets('Copy CSV puts the server\'s CSV on the clipboard',
        (tester) async {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final repo = FakeAdminManagementRepository()
        ..reports[ReportKind.bookings] = bookingsReport()
        ..csv =
            'Booking,Status\r\nFF-000001,completed\r\nFF-000002,cancelled\r\n';
      await _open(tester, AppRoutes.adminReports, management: repo);

      await tapKey(tester, 'report-export');
      expect(repo.exported, [ReportKind.bookings]);
      expect(copied.single, repo.csv);
      expect(find.text('CSV copied (2 rows). Paste it into a spreadsheet.'),
          findsOneWidget);
    });

    testWidgets('says when the export was cut short', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async => null);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final repo = FakeAdminManagementRepository()
        ..reports[ReportKind.bookings] =
            bookingsReport(truncated: true, total: 6000)
        ..csvTruncated = true;
      await _open(tester, AppRoutes.adminReports, management: repo);
      expect(find.byKey(const ValueKey('report-truncated')), findsOneWidget);
      expect(find.textContaining('first 2 of 6000 rows'), findsOneWidget);
      await tapKey(tester, 'report-export');
      expect(find.textContaining('the first 1 of 6000 rows'), findsOneWidget);
    });

    testWidgets('an empty report cannot be exported', (tester) async {
      await _open(tester, AppRoutes.adminReports);
      expect(find.byKey(const ValueKey('report-empty')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('report-export')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('a failed export is reported', (tester) async {
      final repo = FakeAdminManagementRepository()
        ..reports[ReportKind.bookings] = bookingsReport()
        ..exportError = _offline;
      await _open(tester, AppRoutes.adminReports, management: repo);
      await tapKey(tester, 'report-export');
      expect(find.text('No internet connection.'), findsOneWidget);
    });

    testWidgets('shows an error with Retry', (tester) async {
      final repo = FakeAdminManagementRepository()..error = _offline;
      await _open(tester, AppRoutes.adminReports, management: repo);
      expect(find.text('No internet connection.'), findsOneWidget);
    });
  });

  group('admin notifications', () {
    FakeNotificationRepository feed() => FakeNotificationRepository(items: [
          notification(
            id: 'n1',
            kind: 'admin_booking_paid',
            title: 'New booking paid',
            body: 'FF-000001 is paid and needs a driver.',
          ),
          notification(
            id: 'n2',
            kind: 'admin_review_received',
            title: 'New review',
            body: '5-star review for FF-000002.',
            bookingId: 'b2',
            read: true,
          ),
        ]);

    testWidgets('lists the admin feed with unread ones marked', (tester) async {
      final repo = feed();
      await _open(tester, AppRoutes.adminNotifications,
          adminNotifications: repo);
      expect(find.text('New booking paid'), findsOneWidget);
      expect(find.text('New review'), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot-n1')), findsOneWidget);
      expect(find.byKey(const ValueKey('unread-dot-n2')), findsNothing);
      expect(find.text('Unread (1)'), findsOneWidget);
    });

    testWidgets('filters to unread only', (tester) async {
      final repo = feed();
      await _open(tester, AppRoutes.adminNotifications,
          adminNotifications: repo);
      await tapKey(tester, 'notifications-unread');
      expect(find.text('New booking paid'), findsOneWidget);
      expect(find.text('New review'), findsNothing);
    });

    testWidgets('opening one marks it read and goes to its booking',
        (tester) async {
      final repo = feed();
      await _open(tester, AppRoutes.adminNotifications,
          adminNotifications: repo);
      await tapKey(tester, 'notification-n1');
      expect(repo.marked.single, ['n1']);
      expect(repo.items.first.isRead, isTrue);
      // On the booking's own page now, not on the feed.
      expect(find.byKey(const ValueKey('mark-all-read')), findsNothing);
    });

    testWidgets('mark all read clears every unread dot', (tester) async {
      final repo = feed();
      await _open(tester, AppRoutes.adminNotifications,
          adminNotifications: repo);
      await tapKey(tester, 'mark-all-read');
      expect(repo.marked.last, isNull);
      expect(find.byKey(const ValueKey('unread-dot-n1')), findsNothing);
      expect(find.text('All notifications marked as read'), findsOneWidget);
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('mark-all-read')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('has an empty state and an error', (tester) async {
      final repo = FakeNotificationRepository();
      await _open(tester, AppRoutes.adminNotifications,
          adminNotifications: repo);
      expect(find.textContaining('No notifications yet'), findsOneWidget);

      repo.error = _offline;
      goTo(tester, AppRoutes.adminCustomers);
      await tester.pumpAndSettle();
      goTo(tester, AppRoutes.adminNotifications);
      await tester.pumpAndSettle();
      expect(find.text('No internet connection.'), findsWidgets);
    });

    testWidgets('the bell shows the unread count and opens the feed',
        (tester) async {
      final repo = feed();
      await _open(tester, AppRoutes.adminHome, adminNotifications: repo);
      expect(find.byKey(const ValueKey('admin-notifications-bell')),
          findsOneWidget);
      expect(find.text('1'), findsWidgets);
      await tapKey(tester, 'admin-notifications-bell');
      expect(find.byKey(const ValueKey('mark-all-read')), findsOneWidget);
      // The feed itself does not repeat the bell.
      expect(
          find.byKey(const ValueKey('admin-notifications-bell')), findsNothing);
    });
  });

  group('access', () {
    testWidgets('customers and drivers cannot open the new admin pages',
        (tester) async {
      for (final role in [UserRole.customer, UserRole.driver]) {
        _size(tester, 400, 1000);
        await AppHarness(role: role).pump(tester);
        for (final route in [
          AppRoutes.adminCustomers,
          AppRoutes.adminCustomer('c1'),
          AppRoutes.adminReviews,
          AppRoutes.adminAnalytics,
          AppRoutes.adminRefunds,
          AppRoutes.adminReports,
          AppRoutes.adminNotifications,
        ]) {
          goTo(tester, route);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('customers-search')), findsNothing,
              reason: '$role $route');
          expect(find.byKey(const ValueKey('reports')), findsNothing);
          expect(find.byKey(const ValueKey('analytics')), findsNothing);
        }
      }
    });
  });
}
