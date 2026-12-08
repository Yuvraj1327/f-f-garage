import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/models/dashboard.dart';

/// Collected, refunded and net revenue as plain figures.
class RevenueFigures extends StatelessWidget {
  const RevenueFigures(
      {super.key, required this.data, this.refundsOnly = false});

  final AdminDashboard data;
  final bool refundsOnly;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget figure(String label, double value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.bodySmall),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(value),
                  style: textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        );
    return Row(
      key: const ValueKey('revenue-figures'),
      children: refundsOnly
          ? [figure('Total refunded', data.revenueRefunded)]
          : [
              figure('Collected', data.revenueCollected),
              figure('Refunded', data.revenueRefunded),
              figure('Net', data.revenueNet),
            ],
    );
  }
}
