import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/star_rating.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../../auth/presentation/widgets/auth_widgets.dart';
import 'booking_widgets.dart';

/// Whether this booking can be rated, and the customer's own review if they
/// wrote one (`GET /bookings/{id}/review`).
final bookingReviewProvider =
    FutureProvider.autoDispose.family<BookingReviewState, String>(
  (ref, bookingId) => ref.watch(reviewRepositoryProvider).state(bookingId),
);

/// "Rate this service" on a completed booking, or the rating already given.
/// Nothing is shown for a booking that cannot be reviewed.
class ReviewSection extends ConsumerWidget {
  const ReviewSection({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookingReviewProvider(bookingId));
    return state.when(
      skipLoadingOnRefresh: true,
      loading: () => const SizedBox.shrink(),
      // A failed lookup must not get in the way of the booking itself.
      error: (error, _) => SectionCard(
        title: 'Your review',
        children: [
          Text(errorMessage(error), key: const ValueKey('review-error')),
          TextButton(
            key: const ValueKey('review-retry'),
            onPressed: () => ref.invalidate(bookingReviewProvider(bookingId)),
            child: const Text('Try again'),
          ),
        ],
      ),
      data: (data) {
        final review = data.review;
        if (review != null) {
          return SectionCard(
            title: 'Your review',
            children: [
              StarRating(rating: review.rating, size: 24),
              if (review.comment != null) ...[
                const SizedBox(height: 8),
                Text(review.comment!, key: const ValueKey('review-comment')),
              ],
            ],
          );
        }
        if (!data.canReview) return const SizedBox.shrink();
        return _RateForm(bookingId: bookingId);
      },
    );
  }
}

class _RateForm extends ConsumerStatefulWidget {
  const _RateForm({required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<_RateForm> createState() => _RateFormState();
}

class _RateFormState extends ConsumerState<_RateForm> {
  final _comment = TextEditingController();
  int _rating = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_rating == 0) {
      setState(() => _error = 'Choose a rating from 1 to 5 stars.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(reviewRepositoryProvider).submit(
            widget.bookingId,
            rating: _rating,
            comment: _comment.text,
          );
      if (!mounted) return;
      ref.invalidate(bookingReviewProvider(widget.bookingId));
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Rate this service',
      children: [
        Text(
          'How was your service? Your rating helps the garage improve.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Center(
          child: StarPicker(
            rating: _rating,
            onChanged:
                _busy ? (_) {} : (value) => setState(() => _rating = value),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('review-comment-field'),
          controller: _comment,
          enabled: !_busy,
          maxLines: 3,
          maxLength: 1000,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Comment (optional)',
            alignLabelWithHint: true,
          ),
        ),
        if (_error != null) MessageBanner(message: _error!),
        const SizedBox(height: 8),
        BusyButton(label: 'Submit review', busy: _busy, onPressed: _submit),
      ],
    );
  }
}
