import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/experience.dart';
import '../providers/experience_providers.dart';

/// Answers the app can always give, used until the garage adds its own FAQs.
const List<(String, String)> builtInFaqs = [
  (
    'How do I track my booking?',
    'Open My bookings and tap a booking. The progress list shows each step, '
        'and Notifications tells you when something changes.',
  ),
  (
    'How do I change or cancel a booking?',
    'Open the booking and choose Change address or time, or Cancel booking. '
        'These are possible until shortly before your slot starts; after that, '
        'please contact us.',
  ),
  (
    'My payment failed or is stuck',
    'Open the booking and tap the Pay button to try again. If money left your '
        'account but the booking still says Awaiting payment, contact us with '
        'the booking code.',
  ),
  (
    'My area is not serviceable',
    'Use the PIN code check on the home screen. We add new areas over time; '
        'contact us to ask about yours.',
  ),
];

/// The FAQs the garage manages, or the built-in answers while it has none.
/// A failed load also falls back, because help should never be unavailable.
List<(String, String)> _questions(AsyncValue<List<Faq>> faqs) {
  final list = faqs.valueOrNull;
  if (list != null && list.isNotEmpty) {
    return [for (final f in list) (f.question, f.answer)];
  }
  return builtInFaqs;
}

/// Expandable "Common questions" card (used on the support screen).
class FaqCard extends ConsumerWidget {
  const FaqCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = _questions(ref.watch(faqsProvider));
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Common questions',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final (question, answer) in items)
            ExpansionTile(
              title: Text(question),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(answer)],
            ),
        ],
      ),
    );
  }
}

/// The FAQs on a page of their own.
class FaqScreen extends ConsumerWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faqs = ref.watch(faqsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('FAQs')),
      body: SafeArea(
        child: faqs.isLoading
            ? const ListSkeleton(count: 4)
            : RefreshIndicator(
                onRefresh: () => ref.refresh(faqsProvider.future),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (faqs.hasError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          errorMessage(faqs.error!),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    const FaqCard(),
                  ],
                ),
              ),
      ),
    );
  }
}
