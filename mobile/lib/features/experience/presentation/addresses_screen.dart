import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/experience.dart';
import '../../../data/providers/data_providers.dart';
import '../providers/experience_providers.dart';

/// The customer's saved addresses: add, edit, remove and pick a default.
class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    SavedAddress address,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove address?',
      message: '${address.label}: ${address.oneLine}',
      confirmLabel: 'Remove',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(experienceRepositoryProvider).deleteAddress(address.id);
      ref.invalidate(addressesProvider);
      if (context.mounted) showSuccessSnack(context, 'Address removed.');
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  Future<void> _makeDefault(
    BuildContext context,
    WidgetRef ref,
    SavedAddress address,
  ) async {
    try {
      await ref.read(experienceRepositoryProvider).setDefaultAddress(address.id);
      ref.invalidate(addressesProvider);
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressesProvider);
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved addresses')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-address'),
        onPressed: () => showAddressSheet(context),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add address'),
      ),
      body: SafeArea(
        child: AsyncView<List<SavedAddress>>(
          value: addresses,
          loading: const ListSkeleton(count: 3),
          onRetry: () => ref.invalidate(addressesProvider),
          builder: (items) => RefreshIndicator(
            onRefresh: () => ref.refresh(addressesProvider.future),
            child: items.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 80),
                      EmptyView(
                        icon: Icons.place_outlined,
                        message: 'No saved addresses yet.\n'
                            'Save your home or work address to book faster.',
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    children: [
                      for (final a in items)
                        Card(
                          key: ValueKey('address-${a.id}'),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                            child: Row(
                              children: [
                                Icon(
                                  a.label.toLowerCase() == 'work'
                                      ? Icons.work_outline
                                      : Icons.home_outlined,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(a.label,
                                                style: textTheme.titleMedium),
                                          ),
                                          if (a.isDefault) ...[
                                            const SizedBox(width: 8),
                                            Text(
                                              'Default',
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      Text(a.oneLine,
                                          style: textTheme.bodyMedium),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  key: ValueKey('address-menu-${a.id}'),
                                  tooltip: 'Address options',
                                  onSelected: (value) {
                                    switch (value) {
                                      case 'edit':
                                        showAddressSheet(context, existing: a);
                                      case 'default':
                                        _makeDefault(context, ref, a);
                                      default:
                                        _remove(context, ref, a);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                        value: 'edit', child: Text('Edit')),
                                    if (!a.isDefault)
                                      const PopupMenuItem(
                                        value: 'default',
                                        child: Text('Make default'),
                                      ),
                                    const PopupMenuItem(
                                        value: 'remove',
                                        child: Text('Remove')),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to add a new address, or edit [existing].
Future<void> showAddressSheet(BuildContext context, {SavedAddress? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddressForm(existing: existing),
  );
}

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm({this.existing});

  final SavedAddress? existing;

  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final _formKey = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.existing?.label ?? '');
  late final _line =
      TextEditingController(text: widget.existing?.addressLine ?? '');
  late final _landmark =
      TextEditingController(text: widget.existing?.landmark ?? '');
  late final _city = TextEditingController(text: widget.existing?.city ?? '');
  late final _pincode =
      TextEditingController(text: widget.existing?.pincode ?? '');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _line.dispose();
    _landmark.dispose();
    _city.dispose();
    _pincode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(experienceRepositoryProvider);
    final pin = Validators.normalizePincode(_pincode.text);
    try {
      if (widget.existing == null) {
        await repo.addAddress(
          label: _label.text,
          addressLine: _line.text,
          landmark: _landmark.text,
          city: _city.text,
          pincode: pin,
        );
      } else {
        await repo.updateAddress(
          widget.existing!.id,
          label: _label.text,
          addressLine: _line.text,
          landmark: _landmark.text,
          city: _city.text,
          pincode: pin,
          state: widget.existing!.state,
        );
      }
      ref.invalidate(addressesProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      showSuccessSnack(context, 'Address saved.');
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
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + inset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Add address' : 'Edit address',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
              TextFormField(
                key: const ValueKey('address-label'),
                controller: _label,
                textCapitalization: TextCapitalization.words,
                validator: (v) =>
                    Validators.requiredText(v, label: 'Label', max: 30),
                decoration:
                    const InputDecoration(labelText: 'Label (Home, Work...)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const ValueKey('address-line'),
                controller: _line,
                textCapitalization: TextCapitalization.sentences,
                validator: (v) =>
                    Validators.requiredText(v, label: 'Address', max: 200),
                decoration: const InputDecoration(
                  labelText: 'House / street / area',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _landmark,
                validator: (v) =>
                    Validators.optionalText(v, label: 'Landmark', max: 100),
                decoration:
                    const InputDecoration(labelText: 'Landmark (optional)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('address-city'),
                      controller: _city,
                      validator: (v) =>
                          Validators.requiredText(v, label: 'City', max: 60),
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('address-pincode'),
                      controller: _pincode,
                      keyboardType: TextInputType.number,
                      validator: Validators.pincode,
                      decoration: const InputDecoration(labelText: 'PIN code'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('address-save'),
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save address'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
