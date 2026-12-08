import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/star_rating.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';
import '../providers/admin_providers.dart';

/// What customers said about completed services, from `GET /admin/reviews`.
/// An admin can hide a review (customers stop seeing it and it leaves the
/// average) or publish it again.
class AdminReviewsScreen extends ConsumerStatefulWidget {
  const AdminReviewsScreen({super.key});

  @override
  ConsumerState<AdminReviewsScreen> createState() => _AdminReviewsScreenState();
}

class _AdminReviewsScreenState extends ConsumerState<AdminReviewsScreen> {
  final _controller = PagedListController<AdminReview>();
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  ReviewStatus? _status;
  int? _rating;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted && text.trim() != _query) {
        setState(() => _query = text.trim());
      }
    });
  }

  Future<void> _moderate(AdminReview review, ReviewStatus next) async {
    if (next == ReviewStatus.hidden) {
      final ok = await confirmAction(
        context,
        title: 'Hide this review?',
        message:
            'Customers will no longer see it and it will not count towards '
            'the average rating. You can publish it again later.',
        confirmLabel: 'Hide',
      );
      if (!ok || !mounted) return;
    }
    try {
      await ref
          .read(adminManagementRepositoryProvider)
          .moderateReview(review.id, next);
      if (!mounted) return;
      // The list shows the new state without losing the place in it.
      _controller.update((r) => r.id == review.id, (r) => r.withStatus(next));
      ref.invalidate(adminReviewSummaryProvider);
      showSnack(
        context,
        next == ReviewStatus.hidden ? 'Review hidden' : 'Review published',
      );
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      section: AdminSection.reviews,
      body: SafeArea(
        child: Column(
          children: [
            const _SummaryCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: TextField(
                key: const ValueKey('reviews-search'),
                controller: _search,
                onChanged: _onSearch,
                decoration: const InputDecoration(
                  hintText: 'Search comment, service or customer',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            SizedBox(
              height: 52,
              child: ListView(
                key: const ValueKey('review-filters'),
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterPill(
                      key: const ValueKey('review-status-all'),
                      label: 'All',
                      selected: _status == null,
                      onSelected: () => setState(() => _status = null),
                    ),
                  ),
                  for (final s in ReviewStatus.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        key: ValueKey('review-status-${s.name}'),
                        label: s.label,
                        selected: _status == s,
                        onSelected: () => setState(() => _status = s),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int?>(
                        key: const ValueKey('review-rating'),
                        value: _rating,
                        hint: const Text('Any rating'),
                        items: [
                          const DropdownMenuItem(
                              value: null, child: Text('Any rating')),
                          for (var star = 5; star >= 1; star--)
                            DropdownMenuItem(
                              value: star,
                              child: Text('$star star${star == 1 ? '' : 's'}'),
                            ),
                        ],
                        onChanged: (value) => setState(() => _rating = value),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PagedList<AdminReview>(
                controller: _controller,
                resetKey: (_query, _status, _rating),
                emptyIcon: Icons.star_outline,
                emptyMessage: _query.isNotEmpty ||
                        _status != null ||
                        _rating != null
                    ? 'No reviews match.'
                    : 'No reviews yet. Customers can rate a service once it is '
                        'completed.',
                loadMoreKey: const ValueKey('reviews-load-more'),
                fetch: (offset, limit) async {
                  final page =
                      await ref.read(adminManagementRepositoryProvider).reviews(
                            status: _status,
                            rating: _rating,
                            query: _query,
                            limit: limit,
                            offset: offset,
                          );
                  return PagedResult(items: page.items, total: page.total);
                },
                headerBuilder: (context, total, _) => Text(
                  '$total review${total == 1 ? '' : 's'}',
                  key: const ValueKey('reviews-total'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                itemBuilder: (context, review) =>
                    _ReviewCard(review: review, onModerate: _moderate),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(adminReviewSummaryProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AsyncView<ReviewSummary>(
            value: summary,
            loading: const SizedBox(
              height: 72,
              child: Center(child: CircularProgressIndicator()),
            ),
            onRetry: () => ref.invalidate(adminReviewSummaryProvider),
            builder: (s) => _SummaryBody(summary: s),
          ),
        ),
      ),
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.summary});

  final ReviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final average = summary.averageRating;
    final biggest =
        summary.byRating.values.fold<int>(0, (a, b) => a > b ? a : b);
    return Row(
      children: [
        SizedBox(
          width: 104,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                average == null ? '-' : average.toStringAsFixed(1),
                key: const ValueKey('reviews-average'),
                style: textTheme.displaySmall,
              ),
              if (average != null) StarRating(rating: average.round()),
              const SizedBox(height: 4),
              Text(
                '${summary.published} published'
                '${summary.hidden > 0 ? ' · ${summary.hidden} hidden' : ''}',
                key: const ValueKey('reviews-counts'),
                textAlign: TextAlign.center,
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            children: [
              for (var star = 5; star >= 1; star--)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 14,
                        child: Text('$star', style: textTheme.labelSmall),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 8,
                            value: biggest == 0
                                ? 0
                                : (summary.byRating[star] ?? 0) / biggest,
                            backgroundColor: scheme.surfaceContainerHighest,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${summary.byRating[star] ?? 0}',
                          key: ValueKey('reviews-stars-$star'),
                          textAlign: TextAlign.end,
                          style: textTheme.labelSmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review, required this.onModerate});

  final AdminReview review;
  final Future<void> Function(AdminReview review, ReviewStatus next) onModerate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hidden = review.status == ReviewStatus.hidden;
    return Card(
      key: ValueKey('review-${review.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StarRating(rating: review.rating),
                const Spacer(),
                StatusBadge(
                  label: review.status.label,
                  tone: hidden ? BadgeTone.neutral : BadgeTone.success,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (review.comment != null)
              Text(review.comment!, style: textTheme.bodyLarge)
            else
              Text('No comment',
                  style: textTheme.bodyMedium
                      ?.copyWith(fontStyle: FontStyle.italic)),
            const SizedBox(height: 8),
            Text(
              '${review.customerName ?? 'Customer'}  ·  '
              '${review.serviceName} (${review.packageName})',
              style: textTheme.bodySmall,
            ),
            Text(
              '${review.bookingCode}  ·  ${formatDateTime(review.createdAt)}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  key: ValueKey('review-booking-${review.id}'),
                  onPressed: () =>
                      context.push(AppRoutes.adminBooking(review.bookingId)),
                  child: const Text('View booking'),
                ),
                hidden
                    ? FilledButton.tonalIcon(
                        key: ValueKey('review-publish-${review.id}'),
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48)),
                        onPressed: () =>
                            onModerate(review, ReviewStatus.published),
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Publish'),
                      )
                    : OutlinedButton.icon(
                        key: ValueKey('review-hide-${review.id}'),
                        onPressed: () =>
                            onModerate(review, ReviewStatus.hidden),
                        icon: const Icon(Icons.visibility_off_outlined),
                        label: const Text('Hide'),
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
