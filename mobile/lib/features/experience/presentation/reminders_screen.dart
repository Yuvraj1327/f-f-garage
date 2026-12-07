import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/experience.dart';
import '../../../data/models/vehicle.dart';
import '../../../data/providers/data_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import '../providers/experience_providers.dart';

/// Maintenance reminders the customer set for their vehicles. Dates are always
/// the customer's own; nothing here is generated. The notification switch
/// records whether they want an alert; delivery needs push notifications,
/// which the backend does not send yet.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider);
    final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance reminders')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-reminder'),
        onPressed: vehicles.isEmpty
            ? () => showSnack(context, 'Add a vehicle to your garage first.')
            : () => showReminderSheet(context, vehicles),
        icon: const Icon(Icons.add_alarm_outlined),
        label: const Text('Add reminder'),
      ),
      body: SafeArea(
        child: AsyncView<List<MaintenanceReminder>>(
          value: reminders,
          loading: const ListSkeleton(count: 3),
          onRetry: () => ref.invalidate(remindersProvider),
          builder: (items) {
            final now = DateTime.now();
            final overdue = items.where((r) => r.isOverdue(now)).toList();
            final upcoming =
                items.where((r) => !r.isDone && !r.isOverdue(now)).toList();
            final done = items.where((r) => r.isDone).toList();
            return RefreshIndicator(
              onRefresh: () => ref.refresh(remindersProvider.future),
              child: items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        EmptyView(
                          icon: Icons.event_repeat_outlined,
                          message: 'No reminders yet.\nPick a date for your '
                              'next service, oil change or brake check.',
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      children: [
                        if (overdue.isNotEmpty) ...[
                          const SectionHeader(title: 'Overdue'),
                          for (final r in overdue)
                            _ReminderCard(reminder: r, vehicles: vehicles),
                        ],
                        if (upcoming.isNotEmpty) ...[
                          const SectionHeader(title: 'Upcoming'),
                          for (final r in upcoming)
                            _ReminderCard(reminder: r, vehicles: vehicles),
                        ],
                        if (done.isNotEmpty) ...[
                          const SectionHeader(title: 'Completed'),
                          for (final r in done)
                            _ReminderCard(reminder: r, vehicles: vehicles),
                        ],
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _ReminderCard extends ConsumerWidget {
  const _ReminderCard({required this.reminder, required this.vehicles});

  final MaintenanceReminder reminder;
  final List<Vehicle> vehicles;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      ref.invalidate(remindersProvider);
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(experienceRepositoryProvider);
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final vehicle = vehicles.where((v) => v.id == reminder.vehicleId).firstOrNull;
    final overdue = reminder.isOverdue(DateTime.now());
    return Card(
      key: ValueKey('reminder-${reminder.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reminder.title,
                    style: textTheme.titleMedium?.copyWith(
                      decoration:
                          reminder.isDone ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  key: ValueKey('reminder-menu-${reminder.id}'),
                  tooltip: 'Reminder options',
                  onSelected: (value) async {
                    if (value == 'delete') {
                      final ok = await confirmAction(
                        context,
                        title: 'Delete reminder?',
                        message: reminder.title,
                        confirmLabel: 'Delete',
                      );
                      if (ok && context.mounted) {
                        await _run(
                            context, ref, () => repo.deleteReminder(reminder.id));
                      }
                    } else if (value == 'reopen') {
                      await _run(
                          context, ref, () => repo.reopenReminder(reminder.id));
                    }
                  },
                  itemBuilder: (_) => [
                    if (reminder.isDone)
                      const PopupMenuItem(
                          value: 'reopen', child: Text('Mark as not done')),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
            Text(
              [
                if (vehicle != null)
                  '${vehicle.title} (${vehicle.registrationPretty})',
                reminder.task.label,
              ].join(' · '),
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              reminder.isDone
                  ? 'Done ${formatDate(reminder.completedAt!)}'
                  : 'Due ${formatDate(reminder.dueDate)}',
              style: textTheme.bodyMedium?.copyWith(
                color: overdue ? scheme.error : null,
                fontWeight: overdue ? FontWeight.w600 : null,
              ),
            ),
            if (reminder.notes != null) Text(reminder.notes!),
            if (!reminder.isDone) ...[
              Row(
                children: [
                  const Icon(Icons.notifications_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Notify me', style: textTheme.bodyMedium),
                  ),
                  Switch(
                    key: ValueKey('reminder-notify-${reminder.id}'),
                    value: reminder.notify,
                    onChanged: (v) => _run(
                      context,
                      ref,
                      () => repo.setReminderNotify(reminder.id, v),
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonalIcon(
                    key: ValueKey('reminder-done-${reminder.id}'),
                    onPressed: () => _run(
                      context,
                      ref,
                      () => repo.completeReminder(reminder.id),
                    ),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Mark as done'),
                  ),
                  OutlinedButton.icon(
                    key: ValueKey('reminder-book-${reminder.id}'),
                    onPressed: () => context.push(AppRoutes.browseServices),
                    icon: const Icon(Icons.build_outlined, size: 18),
                    label: const Text('Book a service'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showReminderSheet(BuildContext context, List<Vehicle> vehicles) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ReminderForm(vehicles: vehicles),
  );
}

class _ReminderForm extends ConsumerStatefulWidget {
  const _ReminderForm({required this.vehicles});

  final List<Vehicle> vehicles;

  @override
  ConsumerState<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends ConsumerState<_ReminderForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  late String _vehicleId = (ref.read(selectedVehicleProvider) ??
          widget.vehicles.first)
      .id;
  ReminderTask _task = ReminderTask.generalService;
  // Chosen by the customer: no date is suggested.
  DateTime? _due;
  bool _notify = true;
  bool _busy = false;
  bool _dateMissing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title.text = _task.label;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (picked != null) {
      setState(() {
        _due = picked;
        _dateMissing = false;
      });
    }
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _dateMissing = _due == null);
    if (_busy || !valid || _due == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(experienceRepositoryProvider).addReminder(
            vehicleId: _vehicleId,
            task: _task,
            title: _title.text,
            dueDate: _due!,
            notes: _notes.text,
            notify: _notify,
          );
      ref.invalidate(remindersProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      showSuccessSnack(context, 'Reminder saved.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + inset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add reminder',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
              DropdownButtonFormField<String>(
                key: const ValueKey('reminder-vehicle'),
                initialValue: _vehicleId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Vehicle'),
                items: [
                  for (final v in widget.vehicles)
                    DropdownMenuItem(
                      value: v.id,
                      child: Text('${v.title} (${v.registrationPretty})',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _vehicleId = v ?? _vehicleId),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ReminderTask>(
                key: const ValueKey('reminder-task'),
                initialValue: _task,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'What is it for?'),
                items: [
                  for (final t in ReminderTask.values)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (t) => setState(() {
                  final previous = _task;
                  _task = t ?? _task;
                  // Keep a title the customer typed; follow the task otherwise.
                  if (_title.text == previous.label) _title.text = _task.label;
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('reminder-title'),
                controller: _title,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Enter a short title'
                    : (v!.trim().length > 80 ? 'At most 80 characters' : null),
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 12),
              InkWell(
                key: const ValueKey('reminder-date'),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Remind me on',
                    suffixIcon: const Icon(Icons.calendar_today_outlined),
                    errorText: _dateMissing ? 'Choose a date' : null,
                  ),
                  child: Text(_due == null ? 'Choose a date' : formatDate(_due!)),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLength: 300,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Notes (optional)'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify me'),
                value: _notify,
                onChanged: (v) => setState(() => _notify = v),
              ),
              FilledButton(
                key: const ValueKey('reminder-save'),
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save reminder'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
