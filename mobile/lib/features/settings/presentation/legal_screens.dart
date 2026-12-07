import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/support_contact.dart';
import '../../support/providers/support_providers.dart';

/// A page of titled paragraphs.
class _LegalPage extends StatelessWidget {
  const _LegalPage({
    required this.title,
    required this.sections,
    this.footer,
  });

  final String title;
  final List<(String, String)> sections;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            for (final (heading, body) in sections) ...[
              Text(heading, style: textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(body, style: textTheme.bodyLarge),
              const SizedBox(height: 20),
            ],
            if (footer != null) Text(footer!, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

String _percent(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : '$value';

/// What booking through the app means, in plain words. The advance share comes
/// from the garage's own setting; the rest describes how the app works.
class TermsScreen extends ConsumerWidget {
  const TermsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(supportContactProvider);
    return contact.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Terms and Conditions')),
        body: const ListSkeleton(count: 3),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: const Text('Terms and Conditions')),
        body: ErrorView(
          message: errorMessage(error),
          onRetry: () => ref.invalidate(supportContactProvider),
        ),
      ),
      data: (SupportContact data) => _LegalPage(
        title: 'Terms and Conditions',
        sections: [
          (
            'Booking',
            'A booking is confirmed once the advance payment is received. '
                'You choose the service, the address and a time slot. Prices '
                'are set by the garage and checked by the server.',
          ),
          (
            'Payment',
            'You pay ${_percent(data.advancePercent)}% as an advance when you '
                'book, and the remaining amount after the service is '
                'completed. Any extra repair is added to the bill only after '
                'you approve it in the app.',
          ),
          (
            'Cancellation and changes',
            'You can change or cancel a booking from its details page until '
                'shortly before the slot starts. See the Refund and '
                'Cancellation Policy for refunds.',
          ),
          (
            'Your responsibilities',
            'Please give an address a mechanic can reach, keep the vehicle '
                'available at the booked time, and tell us about any known '
                'problems.',
          ),
        ],
        footer: 'This is a plain-language summary, not a legal document. '
            '${data.name.isEmpty ? 'The garage' : data.name} may replace it '
            'with its own terms.',
      ),
    );
  }
}

/// The refund policy text the garage configured, or a pointer to support.
class RefundPolicyScreen extends ConsumerWidget {
  const RefundPolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(supportContactProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Refund and Cancellation Policy')),
      body: SafeArea(
        child: AsyncView<SupportContact>(
          value: contact,
          loading: const ListSkeleton(count: 2),
          onRetry: () => ref.invalidate(supportContactProvider),
          builder: (data) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                data.refundPolicy.isEmpty
                    ? 'The garage has not published a refund policy yet. '
                        'Please contact the garage from Help & support '
                        'before cancelling a paid booking.'
                    : data.refundPolicy,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              Text(
                'Refunds are recorded by the garage after a cancellation; '
                'nothing is refunded automatically.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
