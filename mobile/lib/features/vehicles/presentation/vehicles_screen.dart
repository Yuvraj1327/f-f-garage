import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/vehicle.dart';
import '../../../data/providers/data_providers.dart';
import '../../experience/providers/experience_providers.dart';
import '../../home/presentation/home_style.dart';
import '../../profile/presentation/profile_header.dart';
import '../providers/vehicle_providers.dart';

/// My Garage: the customer's saved two-wheelers. Pick the one to service, set a
/// default, open its service history, add, edit or remove. Tapping a vehicle
/// selects it (it is then used for new bookings).
class VehiclesScreen extends ConsumerWidget {
  const VehiclesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(vehiclesProvider);
    final selected = ref.watch(selectedVehicleProvider);
    final addButton = TextButton.icon(
      key: const ValueKey('add-vehicle'),
      onPressed: () => context.push(AppRoutes.vehicleNew),
      icon: const Icon(Icons.add, size: 22),
      label: const Text('Add Vehicle'),
      style: TextButton.styleFrom(
        foregroundColor: HomeColors.blue,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    );
    Widget titleRow() => Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'My Garage',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : HomeColors.navy,
                    ),
                  ),
                ),
              ),
              addButton,
            ],
          ),
        );
    return Scaffold(
      bottomNavigationBar: navFor(ref, NavTab.garage),
      body: AsyncView<List<Vehicle>>(
        value: vehicles,
        loading: const ListSkeleton(count: 2),
        onRetry: () => ref.invalidate(vehiclesProvider),
        builder: (items) {
          return RefreshIndicator(
            onRefresh: () => ref.refresh(vehiclesProvider.future),
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const ProfileHeader(page: ProfilePage.garage),
                titleRow(),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 24),
                    child: EmptyView(
                      icon: Icons.two_wheeler,
                      message: 'No vehicles saved yet.\n'
                          'Add your bike or scooter to book faster.',
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _RemindersSummary(),
                        for (final vehicle in items)
                          _VehicleCard(
                            vehicle: vehicle,
                            selected: vehicle.id == selected?.id,
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// One line about maintenance reminders: how many are overdue or coming up.
class _RemindersSummary extends ConsumerWidget {
  const _RemindersSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider).valueOrNull;
    // A failed load simply hides this card; the reminders screen shows errors.
    if (reminders == null) return const SizedBox.shrink();
    final now = DateTime.now();
    final open = reminders.where((r) => !r.isDone).toList();
    final overdue = open.where((r) => r.isOverdue(now)).length;
    final scheme = Theme.of(context).colorScheme;
    final text = open.isEmpty
        ? 'Set reminders for oil changes, brakes, battery and more'
        : [
            if (overdue > 0) '$overdue overdue',
            '${open.length - overdue} upcoming',
          ].join(' · ');
    return Card(
      key: const ValueKey('reminders-summary'),
      child: ListTile(
        leading: Icon(
          Icons.event_repeat_outlined,
          color: overdue > 0 ? scheme.error : scheme.primary,
        ),
        title: const Text('Maintenance reminders'),
        subtitle: Text(text),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.reminders),
      ),
    );
  }
}

class _VehicleCard extends ConsumerWidget {
  const _VehicleCard({required this.vehicle, required this.selected});

  final Vehicle vehicle;
  final bool selected;

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove vehicle?',
      message: '${vehicle.title} (${vehicle.registrationPretty}) will be '
          'removed from your saved vehicles. Past bookings keep their details.',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(vehicleRepositoryProvider).delete(vehicle.id);
      ref.invalidate(vehiclesProvider);
      if (context.mounted) showSuccessSnack(context, 'Vehicle removed.');
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  Future<void> _makeDefault(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(vehicleRepositoryProvider).setDefault(vehicle.id);
      await ref.read(selectedVehicleIdProvider.notifier).select(vehicle.id);
      ref.invalidate(vehiclesProvider);
      if (context.mounted) {
        showSuccessSnack(context, '${vehicle.title} is now your default.');
      }
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final details = [
      '${vehicle.make} ${vehicle.model}',
      vehicleLabel(vehicle.type),
      if (vehicle.manufacturingYear != null) '${vehicle.manufacturingYear}',
    ].join(' · ');
    return Card(
      key: ValueKey('vehicle-${vehicle.id}'),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            ref.read(selectedVehicleIdProvider.notifier).select(vehicle.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.primary,
                    child: Icon(vehicle.type == VehicleType.bike
                        ? Icons.sports_motorsports_outlined
                        : Icons.electric_scooter_outlined),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(vehicle.title,
                                  style: textTheme.titleMedium,
                                  overflow: TextOverflow.ellipsis),
                            ),
                            if (vehicle.isDefault) ...[
                              const SizedBox(width: 8),
                              const StatusBadge(
                                key: ValueKey('default-badge'),
                                label: 'Default',
                                tone: BadgeTone.info,
                              ),
                            ],
                          ],
                        ),
                        Text(details, style: textTheme.bodySmall),
                        Text(vehicle.registrationPretty,
                            style: textTheme.labelLarge),
                      ],
                    ),
                  ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.check_circle,
                          color: scheme.primary, semanticLabel: 'Selected'),
                    ),
                  PopupMenuButton<String>(
                    key: ValueKey('vehicle-menu-${vehicle.id}'),
                    tooltip: 'Vehicle options',
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          context.push(AppRoutes.vehicleEdit(vehicle.id));
                        case 'default':
                          _makeDefault(context, ref);
                        default:
                          _remove(context, ref);
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                      if (!vehicle.isDefault)
                        const PopupMenuItem(
                          value: 'default',
                          child: Text('Set as default'),
                        ),
                      const PopupMenuItem(
                          value: 'remove', child: Text('Remove')),
                    ],
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey('vehicle-history-${vehicle.id}'),
                  onPressed: () =>
                      context.push(AppRoutes.vehicleHistory(vehicle.id)),
                  icon: const Icon(Icons.history, size: 20),
                  label: const Text('Service history'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
