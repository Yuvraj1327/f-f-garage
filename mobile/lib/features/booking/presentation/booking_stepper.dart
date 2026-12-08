import 'package:flutter/material.dart';

import '../../../data/models/enums.dart';
import '../../home/presentation/home_style.dart';

/// Booked - Assigned - In Service - Completed, as ticks joined by a line: the
/// ticks are what has happened, the ringed step is where the booking is now.
/// Cancelled bookings have none.
class BookingStepper extends StatelessWidget {
  const BookingStepper({super.key, required this.status});

  final BookingStatus status;

  static const List<String> labels = [
    'Booked',
    'Assigned',
    'In Service',
    'Completed',
  ];

  /// How many steps are finished (their tick shows).
  static int doneSteps(BookingStatus status) {
    switch (status) {
      case BookingStatus.pendingPayment:
        return 0;
      case BookingStatus.confirmed:
        return 1;
      case BookingStatus.assigned:
      case BookingStatus.onTheWay:
      case BookingStatus.inProgress:
        return 2;
      case BookingStatus.completed:
        return 4;
      case BookingStatus.cancelled:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (status == BookingStatus.cancelled) return const SizedBox.shrink();
    final done = doneSteps(status);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final grey = dark ? const Color(0xFF3A404A) : const Color(0xFFD5DEEC);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'Progress: ${labels[(done >= 4 ? 3 : done).clamp(0, 3)]}',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final column = box.maxWidth / labels.length;
            final reached = (done >= 4 ? 3 : done).clamp(0, 3);
            return Stack(
              children: [
                // The line behind the circles: grey, with blue up to the
                // current step.
                Positioned(
                  left: column / 2,
                  right: column / 2,
                  top: 11,
                  height: 3,
                  child: Row(
                    children: [
                      Expanded(
                        flex: reached,
                        child: const ColoredBox(color: HomeColors.blue),
                      ),
                      Expanded(
                        flex: 3 - reached,
                        child: ColoredBox(color: grey),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      Expanded(
                        child: Column(
                          children: [
                            _Dot(
                              state: i < done
                                  ? _DotState.done
                                  : i == done
                                      ? _DotState.current
                                      : _DotState.todo,
                              grey: grey,
                              dark: dark,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 12,
                                fontWeight: i == done
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: i <= done
                                    ? (dark ? Colors.white : HomeColors.navy)
                                    : null,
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

enum _DotState { done, current, todo }

class _Dot extends StatelessWidget {
  const _Dot({required this.state, required this.grey, required this.dark});

  final _DotState state;
  final Color grey;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final page = dark ? const Color(0xFF0A0A0B) : Colors.white;
    switch (state) {
      case _DotState.done:
        return Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(
            color: HomeColors.blue,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check, size: 17, color: Colors.white),
        );
      case _DotState.current:
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: page,
            shape: BoxShape.circle,
            border: Border.all(color: HomeColors.blue, width: 3),
          ),
          child: const Center(
            child: SizedBox(
              width: 10,
              height: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: HomeColors.blue,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        );
      case _DotState.todo:
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: page,
            shape: BoxShape.circle,
            border: Border.all(color: grey, width: 2),
          ),
        );
    }
  }
}
