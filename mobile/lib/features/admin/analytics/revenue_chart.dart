import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/admin_management.dart';

const List<String> _short = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _axisLabel(DateTime d, RevenueGroup group) {
  switch (group) {
    case RevenueGroup.day:
      return '${d.day}';
    case RevenueGroup.week:
      return '${d.day} ${_short[d.month - 1]}';
    case RevenueGroup.month:
      return _short[d.month - 1];
  }
}

/// Bars of what was collected (blue) with what was refunded beside it (red), one
/// pair per period. Scrolls sideways when there are many. Every bar can be
/// pressed or long-pressed for its exact figures.
class RevenueChart extends StatelessWidget {
  const RevenueChart({super.key, required this.points, required this.group});

  final List<RevenuePoint> points;
  final RevenueGroup group;

  static const double _height = 180;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tallest = points.fold<double>(
      0,
      (m, p) => [m, p.collected, p.refunded].reduce((a, b) => a > b ? a : b),
    );
    final slot = group == RevenueGroup.day ? 26.0 : 46.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Key(color: scheme.primary, label: 'Collected'),
            _Key(color: scheme.error, label: 'Refunded'),
            Text('Peak ${formatMoney(tallest)}', style: textTheme.labelSmall),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _height + 24,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = points.length * slot;
              return SingleChildScrollView(
                key: const ValueKey('revenue-chart'),
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width < constraints.maxWidth
                      ? constraints.maxWidth
                      : width,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: width < constraints.maxWidth
                        ? MainAxisAlignment.spaceAround
                        : MainAxisAlignment.start,
                    children: [
                      for (final p in points)
                        SizedBox(
                          width: slot,
                          child: _BarPair(
                            point: p,
                            group: group,
                            tallest: tallest,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );
}

class _BarPair extends StatelessWidget {
  const _BarPair({
    required this.point,
    required this.group,
    required this.tallest,
  });

  final RevenuePoint point;
  final RevenueGroup group;
  final double tallest;

  double _h(double value) {
    if (tallest <= 0 || value <= 0) return 0;
    // A real amount is always visible, however small next to the peak.
    final scaled = RevenueChart._height * value / tallest;
    return scaled < 3 ? 3 : scaled;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = _axisLabel(point.bucket, group);
    final summary = '$label: collected ${formatMoney(point.collected)}, '
        'refunded ${formatMoney(point.refunded)}';
    return Tooltip(
      message: summary,
      triggerMode: TooltipTriggerMode.tap,
      child: Semantics(
        label: summary,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                height: RevenueChart._height,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _Bar(height: _h(point.collected), color: scheme.primary),
                    const SizedBox(width: 2),
                    _Bar(height: _h(point.refunded), color: scheme.error),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            ExcludeSemantics(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      );
}
