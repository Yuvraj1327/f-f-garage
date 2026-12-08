import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/core/network/api_exception.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes_booking.dart';
import '../support/pump_app.dart';

Future<AppHarness> _open(
  WidgetTester tester, {
  BookingStatus status = BookingStatus.completed,
}) async {
  useTallScreen(tester, height: 3000);
  final harness = customerHarness(
    bookings: FakeBookingRepository(
      bookings: [booking(id: 'b1', status: status)],
    ),
  );
  harness.reviewRepo.completed =
      status == BookingStatus.completed ? {'b1'} : {};
  await harness.pump(tester);
  goTo(tester, AppRoutes.booking('b1'));
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  testWidgets('a completed booking offers to rate the service', (tester) async {
    await _open(tester);
    expect(find.text('Rate this service'), findsOneWidget);
    expect(find.byKey(const ValueKey('star-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('review-comment-field')), findsOneWidget);
  });

  testWidgets('a booking that is not completed cannot be rated',
      (tester) async {
    await _open(tester, status: BookingStatus.confirmed);
    expect(find.text('Rate this service'), findsNothing);
    expect(find.text('Your review'), findsNothing);
  });

  testWidgets('choosing stars and writing a comment submits the review',
      (tester) async {
    final harness = await _open(tester);
    await tapKey(tester, 'star-4');
    await tester.enterText(
      find.byKey(const ValueKey('review-comment-field')),
      '  Bike shines  ',
    );
    await tester.tap(find.text('Submit review'));
    await tester.pumpAndSettle();

    expect(harness.reviewRepo.submits.single,
        (bookingId: 'b1', rating: 4, comment: 'Bike shines'));
    // The form turns into the review the customer just gave.
    expect(find.text('Rate this service'), findsNothing);
    expect(find.text('Your review'), findsOneWidget);
    expect(find.text('Bike shines'), findsOneWidget);
  });

  testWidgets('a rating is required', (tester) async {
    final harness = await _open(tester);
    await tester.tap(find.text('Submit review'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a rating from 1 to 5 stars.'), findsOneWidget);
    expect(harness.reviewRepo.submits, isEmpty);
    expect(find.text('Rate this service'), findsOneWidget);
  });

  testWidgets('a comment is optional', (tester) async {
    final harness = await _open(tester);
    await tapKey(tester, 'star-5');
    await tester.tap(find.text('Submit review'));
    await tester.pumpAndSettle();
    expect(harness.reviewRepo.submits.single.comment, isNull);
    expect(find.text('Your review'), findsOneWidget);
    expect(find.byKey(const ValueKey('review-comment')), findsNothing);
  });

  testWidgets('a server refusal is shown and the form stays', (tester) async {
    final harness = await _open(tester);
    harness.reviewRepo.submitError = const ApiException(
      type: ApiErrorType.conflict,
      message: 'This booking has already been reviewed',
      statusCode: 409,
    );
    await tapKey(tester, 'star-2');
    await tester.tap(find.text('Submit review'));
    await tester.pumpAndSettle();
    expect(find.text('This booking has already been reviewed'), findsOneWidget);
    expect(find.text('Rate this service'), findsOneWidget);
  });

  testWidgets('an existing review is shown instead of the form',
      (tester) async {
    useTallScreen(tester, height: 3000);
    final harness = customerHarness(
      bookings: FakeBookingRepository(
        bookings: [booking(id: 'b1', status: BookingStatus.completed)],
      ),
    );
    await harness.reviewRepo.submit('b1', rating: 5, comment: 'Lovely');
    await harness.pump(tester);
    goTo(tester, AppRoutes.booking('b1'));
    await tester.pumpAndSettle();
    expect(find.text('Your review'), findsOneWidget);
    expect(find.text('Lovely'), findsOneWidget);
    expect(find.text('Rate this service'), findsNothing);
  });

  testWidgets('a failed lookup does not break the booking page',
      (tester) async {
    useTallScreen(tester, height: 3000);
    final harness = customerHarness(
      bookings: FakeBookingRepository(
        bookings: [booking(id: 'b1', status: BookingStatus.completed)],
      ),
    );
    harness.reviewRepo.error = ApiException.invalidResponse();
    await harness.pump(tester);
    goTo(tester, AppRoutes.booking('b1'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('review-error')), findsOneWidget);
    expect(find.text('Progress'), findsOneWidget);

    harness.reviewRepo.error = null;
    await tapKey(tester, 'review-retry');
    expect(find.text('Rate this service'), findsOneWidget);
  });
}
