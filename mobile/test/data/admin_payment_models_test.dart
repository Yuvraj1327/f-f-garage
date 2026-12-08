import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/payment.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({bool review = false}) => {
      'id': 'p1',
      'booking_id': 'b1',
      'customer_id': 'c1',
      'provider': 'razorpay',
      'kind': 'advance',
      'status': 'successful',
      'amount': '499.00',
      'currency': 'INR',
      'livemode': false,
      'needs_review': review,
      'review_reason': review ? 'Amount mismatch' : null,
      'created_at': '2026-10-20T10:30:00Z',
      'updated_at': '2026-10-20T10:35:00Z',
    };

void main() {
  test('reads an admin payment page', () {
    final page = AdminPaymentPage.fromJson({
      'items': [_json(), _json(review: true)],
      'total': 7,
      'limit': 25,
      'offset': 0,
    });
    expect(page.total, 7);
    expect(page.items, hasLength(2));
    expect(page.items.first.payment.status, PaymentStatus.successful);
    expect(page.items.first.payment.amount, 499);
    expect(page.items.first.customerId, 'c1');
    expect(page.items.first.needsReview, isFalse);
    expect(page.items.last.needsReview, isTrue);
    expect(page.items.last.reviewReason, 'Amount mismatch');
  });

  test('rejects a page whose items are not a list', () {
    expect(
      () => AdminPaymentPage.fromJson({'items': 'x', 'total': 0}),
      throwsFormatException,
    );
  });
}
