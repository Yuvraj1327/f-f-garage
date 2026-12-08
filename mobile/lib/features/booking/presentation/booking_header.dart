import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/brand_ui.dart';
import '../../home/presentation/home_style.dart';

/// Top of the booking steps (the "Book a Service" reference): a deep-blue wave
/// with the back arrow and the F&F lock-up, then the page title, what this
/// step asks, and the Service / Schedule / Confirm progress.
///
/// [step] is 1 (Service), 2 (Schedule) or 3 (Confirm).
class BookingHeader extends StatelessWidget {
  const BookingHeader({super.key, required this.subtitle, required this.step});

  /// What this step asks, for example "When should we come?".
  final String subtitle;
  final int step;

  static const List<String> steps = ['Service', 'Schedule', 'Confirm'];

  @override
  Widget build(BuildContext context) {
    final s = headerScale(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          compact: true,
          bottomPadding: 10,
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('booking-back'),
                tooltip: 'Back',
                color: dark ? Colors.white : HomeColors.navy,
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.canPop()
                    ? context.pop()
                    : Navigator.maybePop(context),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Book a Service',
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 23 * s,
                      fontWeight: FontWeight.w800,
                      color: dark ? Colors.white : HomeColors.navy,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(subtitle,
                  style: textTheme.bodyMedium?.copyWith(fontSize: 15)),
              const SizedBox(height: 10),
              _Progress(step: step),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final grey = dark ? const Color(0xFF3A404A) : const Color(0xFFD5DEEC);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'Step $step of 3: ${BookingHeader.steps[step - 1]}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final column = box.maxWidth / 3;
            return Stack(
              children: [
                Positioned(
                  left: column / 2,
                  right: column / 2,
                  top: 15,
                  height: 3,
                  child: Row(
                    children: [
                      Expanded(
                        flex: step - 1,
                        child: const ColoredBox(color: HomeColors.blue),
                      ),
                      Expanded(
                          flex: 3 - (step - 1), child: ColoredBox(color: grey)),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (var i = 1; i <= 3; i++)
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: i <= step
                                    ? HomeColors.blue
                                    : (dark
                                        ? const Color(0xFF0A0A0B)
                                        : Colors.white),
                                shape: BoxShape.circle,
                                border: i <= step
                                    ? null
                                    : Border.all(color: grey, width: 2),
                              ),
                              child: Text(
                                '$i',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: i <= step
                                      ? Colors.white
                                      : (dark
                                          ? Colors.white70
                                          : const Color(0xFF64748B)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              BookingHeader.steps[i - 1],
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: i == step
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: i == step
                                    ? HomeColors.blue
                                    : (i < step
                                        ? (dark
                                            ? Colors.white
                                            : HomeColors.navy)
                                        : null),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
