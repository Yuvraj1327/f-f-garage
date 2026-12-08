import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/filter_pill.dart';

/// The longest range the server accepts (days, both ends included).
const int maxRangeDays = 366;

/// Ready-made ranges ending today, plus a custom one.
enum RangePreset {
  last7('Last 7 days', 7),
  last30('Last 30 days', 30),
  last90('Last 90 days', 90),
  custom('Custom', 0);

  const RangePreset(this.label, this.days);

  final String label;
  final int days;
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// The first and last day of [preset] (not for [RangePreset.custom]).
DateTimeRange presetRange(RangePreset preset) {
  final today = _today();
  return DateTimeRange(
    start: today.subtract(Duration(days: preset.days - 1)),
    end: today,
  );
}

/// Pills to pick a date range: the last 7, 30 or 90 days, or any range up to a
/// year. Tells [onChanged] each time the range changes.
class DateRangeBar extends StatefulWidget {
  const DateRangeBar({
    super.key,
    required this.onChanged,
    this.initial = RangePreset.last30,
  });

  final RangePreset initial;
  final void Function(DateTimeRange range) onChanged;

  @override
  State<DateRangeBar> createState() => _DateRangeBarState();
}

class _DateRangeBarState extends State<DateRangeBar> {
  late RangePreset _preset = widget.initial;
  DateTimeRange? _custom;

  Future<void> _pick() async {
    final today = _today();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 3),
      lastDate: today,
      initialDateRange: _custom ?? presetRange(RangePreset.last30),
    );
    if (picked == null || !mounted) return;
    if (picked.duration.inDays + 1 > maxRangeDays) {
      showSnack(context, 'Choose a range of at most a year.');
      return;
    }
    setState(() {
      _preset = RangePreset.custom;
      _custom = picked;
    });
    widget.onChanged(picked);
  }

  void _select(RangePreset preset) {
    if (preset == RangePreset.custom) {
      _pick();
      return;
    }
    if (preset == _preset) return;
    setState(() => _preset = preset);
    widget.onChanged(presetRange(preset));
  }

  @override
  Widget build(BuildContext context) {
    final custom = _custom;
    return SizedBox(
      height: 48,
      child: ListView(
        key: const ValueKey('range-pills'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        children: [
          for (final p in RangePreset.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterPill(
                key: ValueKey('range-${p.name}'),
                label: p == RangePreset.custom &&
                        _preset == RangePreset.custom &&
                        custom != null
                    ? '${formatDate(custom.start)} - ${formatDate(custom.end)}'
                    : p.label,
                selected: p == _preset,
                onSelected: () => _select(p),
              ),
            ),
        ],
      ),
    );
  }
}
