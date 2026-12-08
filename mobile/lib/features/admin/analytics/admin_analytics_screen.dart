import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';
import '../presentation/date_range_bar.dart';
import 'revenue_chart.dart';

/// A revenue request: the days and how to group them.
typedef RevenueQuery = (DateTime from, DateTime to, RevenueGroup group);

final adminRevenueProvider =
    FutureProvider.autoDispose.family<RevenueReport, RevenueQuery>(
  (ref, query) => ref.watch(adminManagementRepositoryProvider).revenue(
        from: query.$1,
        to: query.$2,
        group: query.$3,
      ),
);

const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "20 Oct 2026", "Week of 19 Oct 2026" or "October 2026".
String periodLabel(DateTime bucket, RevenueGroup group) {
  switch (group) {
    case RevenueGroup.day:
      return formatDate(bucket);
    case RevenueGroup.week:
      return 'Week of ${formatDate(bucket)}';
    case RevenueGroup.month:
      return '${_monthNames[bucket.month - 1]} ${bucket.year}';
  }
}

/// Money over time from `GET /admin/analytics/revenue`: collected (successful
/// payments), refunded (recorded refunds) and net, by day, week or month.
class AdminAnalyticsScreen extends ConsumerStatefulWidget {
  const AdminAnalyticsScreen({super.key});

  @override
  ConsumerState<AdminAnalyticsScreen> createState() =>
      _AdminAnalyticsScreenState();
}

class _AdminAnalyticsScreenState extends ConsumerState<AdminAnalyticsScreen> {
  late DateTimeRange _range = presetRange(RangePreset.last30);
  RevenueGroup _group = RevenueGroup.day;

  RevenueQuery get _query => (_range.start, _range.end, _group);

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(adminRevenueProvider(_query));
    return AdminScaffold(
      section: AdminSection.analytics,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminRevenueProvider(_query));
            await ref.read(adminRevenueProvider(_query).future);
          },
          child: ListView(
            key: const ValueKey('analytics'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              DateRangeBar(
                onChanged: (range) => setState(() => _range = range),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<RevenueGroup>(
                  key: const ValueKey('revenue-group'),
                  showSelectedIcon: false,
                  segments: [
                    for (final g in RevenueGroup.values)
                      ButtonSegment(
                        value: g,
                        label: Text(g.label, key: ValueKey('group-${g.name}')),
                      ),
                  ],
                  selected: {_group},
                  onSelectionChanged: (value) =>
                      setState(() => _group = value.first),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AsyncView<RevenueReport>(
                  value: report,
                  loading: const SizedBox(
                    height: 320,
                    child: ListSkeleton(),
                  ),
                  onRetry: () => ref.invalidate(adminRevenueProvider(_query)),
                  builder: (data) => _Body(data: data),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data});

  final RevenueReport data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final active = [
      for (final p in data.points.reversed)
        if (p.payments > 0 || p.refunds > 0) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${formatDate(data.dateFrom)} to ${formatDate(data.dateTo)}',
          key: const ValueKey('analytics-range'),
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _Total('Collected', formatMoney(data.collected), 'collected',
                '${data.payments} payment${data.payments == 1 ? '' : 's'}'),
            const SizedBox(width: 8),
            _Total('Refunded', formatMoney(data.refunded), 'refunded',
                '${data.refunds} refund${data.refunds == 1 ? '' : 's'}'),
            const SizedBox(width: 8),
            _Total('Net', formatMoney(data.net), 'net', 'collected - refunded'),
          ],
        ),
        const SizedBox(height: 16),
        if (!data.hasActivity)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No payments or refunds in this period.',
                key: const ValueKey('analytics-empty'),
                style: textTheme.bodyLarge,
              ),
            ),
          )
        else ...[
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${data.group.label} revenue',
                      style: textTheme.titleMedium),
                  const SizedBox(height: 12),
                  RevenueChart(points: data.points, group: data.group),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Breakdown', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              key: const ValueKey('analytics-breakdown'),
              children: [
                for (var i = 0; i < active.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _Row(point: active[i], group: data.group),
                ],
              ],
            ),
          ),
          if (active.length < data.points.length)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Periods with no payments or refunds are not listed.',
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.value, this.keyName, this.caption);

  final String label;
  final String value;
  final String keyName;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.labelMedium),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value,
                    key: ValueKey('analytics-$keyName'),
                    style: textTheme.titleLarge),
              ),
              const SizedBox(height: 2),
              Text(caption, style: textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.point, required this.group});

  final RevenuePoint point;
  final RevenueGroup group;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(periodLabel(point.bucket, group),
                    style: textTheme.titleSmall),
                Text(
                  '${point.payments} payment${point.payments == 1 ? '' : 's'}'
                  '${point.refunds > 0 ? ' · ${point.refunds} refund${point.refunds == 1 ? '' : 's'}' : ''}',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatMoney(point.net),
                  key: ValueKey('net-${formatApiDateKey(point.bucket)}'),
                  style: textTheme.titleSmall),
              if (point.refunded > 0)
                Text('-${formatMoney(point.refunded)} refunded',
                    style: textTheme.labelSmall?.copyWith(color: scheme.error)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "2026-10-20", used to give each breakdown row a stable key.
String formatApiDateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
