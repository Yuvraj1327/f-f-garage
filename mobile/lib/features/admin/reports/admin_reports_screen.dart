import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/providers/data_providers.dart';
import '../presentation/admin_scaffold.dart';
import '../presentation/date_range_bar.dart';

/// Which report, for which days.
typedef ReportQuery = (ReportKind kind, DateTime from, DateTime to);

final adminReportProvider =
    FutureProvider.autoDispose.family<ReportData, ReportQuery>(
  (ref, query) => ref.watch(adminManagementRepositoryProvider).report(
        query.$1,
        from: query.$2,
        to: query.$3,
      ),
);

/// Bookings, revenue and driver reports for a date range. The preview shows the
/// first rows the server returns; "Copy CSV" fetches the whole report (up to
/// 5,000 rows) from the server and puts it on the clipboard for a spreadsheet.
class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  ReportKind _kind = ReportKind.bookings;
  late DateTimeRange _range = presetRange(RangePreset.last30);
  bool _exporting = false;

  ReportQuery get _query => (_kind, _range.start, _range.end);

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final file = await ref
          .read(adminManagementRepositoryProvider)
          .exportReport(_kind, from: _range.start, to: _range.end);
      await Clipboard.setData(ClipboardData(text: file.csv));
      if (!mounted) return;
      final rows = file.truncated
          ? 'the first ${_rowsIn(file.csv)} of ${file.total} rows'
          : '${file.total} row${file.total == 1 ? '' : 's'}';
      showSnack(
        context,
        'CSV copied ($rows). Paste it into a spreadsheet.',
      );
    } catch (error) {
      if (mounted) showErrorSnack(context, error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  /// Data rows in a CSV (every line but the header), counting quoted line breaks.
  int _rowsIn(String csv) {
    var rows = 0;
    var quoted = false;
    for (final unit in csv.codeUnits) {
      if (unit == 0x22) quoted = !quoted;
      if (unit == 0x0A && !quoted) rows++;
    }
    // The last line has no trailing break when the file does not end with one.
    if (!csv.endsWith('\n')) rows++;
    return rows - 1;
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(adminReportProvider(_query));
    final textTheme = Theme.of(context).textTheme;
    return AdminScaffold(
      section: AdminSection.reports,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminReportProvider(_query));
            await ref.read(adminReportProvider(_query).future);
          },
          child: ListView(
            key: const ValueKey('reports'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SizedBox(
                height: 52,
                child: ListView(
                  key: const ValueKey('report-kinds'),
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  children: [
                    for (final k in ReportKind.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterPill(
                          key: ValueKey('report-kind-${k.name}'),
                          label: k.label,
                          selected: k == _kind,
                          onSelected: () => setState(() => _kind = k),
                        ),
                      ),
                  ],
                ),
              ),
              DateRangeBar(
                  onChanged: (range) => setState(() => _range = range)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(
                  '${_kind.description}: ${formatDate(_range.start)} to '
                  '${formatDate(_range.end)}.',
                  key: const ValueKey('report-description'),
                  style: textTheme.bodySmall,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: AsyncView<ReportData>(
                  value: report,
                  loading: const SizedBox(height: 320, child: ListSkeleton()),
                  onRetry: () => ref.invalidate(adminReportProvider(_query)),
                  builder: (data) => _Preview(
                    data: data,
                    exporting: _exporting,
                    onExport: _export,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.data,
    required this.exporting,
    required this.onExport,
  });

  final ReportData data;
  final bool exporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${data.title}  ·  ${data.total} row${data.total == 1 ? '' : 's'}',
                key: const ValueKey('report-total'),
                style: textTheme.titleMedium,
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('report-export'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: data.total == 0 || exporting ? null : onExport,
              icon: exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.content_copy),
              label: const Text('Copy CSV'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (data.rows.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Nothing in this period.',
                key: const ValueKey('report-empty'),
                style: textTheme.bodyLarge,
              ),
            ),
          )
        else ...[
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              key: const ValueKey('report-table'),
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 44,
                dataRowMinHeight: 40,
                dataRowMaxHeight: 52,
                columns: [
                  for (final c in data.columns) DataColumn(label: Text(c)),
                ],
                rows: [
                  for (final row in data.rows)
                    DataRow(cells: [
                      for (final cell in row)
                        DataCell(Text(cell.isEmpty ? '-' : cell)),
                    ]),
                ],
              ),
            ),
          ),
          if (data.truncated)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Showing the first ${data.rows.length} of ${data.total} rows. '
                'Copy CSV includes up to 5,000.',
                key: const ValueKey('report-truncated'),
                style: textTheme.bodySmall,
              ),
            ),
        ],
      ],
    );
  }
}
