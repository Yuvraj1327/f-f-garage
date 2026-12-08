import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_widgets.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/experience.dart';
import '../../../data/providers/data_providers.dart';
import '../../experience/providers/experience_providers.dart';
import '../presentation/admin_scaffold.dart';

/// Every banner, including switched-off ones, for the admin list.
final adminBannersProvider = FutureProvider.autoDispose<List<HomeBanner>>(
  (ref) => ref.watch(experienceRepositoryProvider).adminBanners(),
);

String _destinationLabel(BannerDestination d) {
  switch (d) {
    case BannerDestination.services:
      return 'Opens Services';
    case BannerDestination.bookings:
      return 'Opens Bookings';
    case BannerDestination.garage:
      return 'Opens My Garage';
    case BannerDestination.offers:
      return 'Opens Offers';
    case BannerDestination.support:
      return 'Opens Support';
    case BannerDestination.service:
      return 'Opens one service';
  }
}

/// The promotional banners on the customer home screen. An admin adds, edits,
/// switches them on or off and deletes them; customers see the active ones.
class AdminBannersScreen extends ConsumerWidget {
  const AdminBannersScreen({super.key});

  void _changed(WidgetRef ref) {
    ref.invalidate(adminBannersProvider);
    // What customers see changes with it.
    ref.invalidate(bannersProvider);
  }

  Future<void> _edit(BuildContext context, WidgetRef ref,
      [HomeBanner? banner]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BannerDialog(banner: banner),
    );
    if (saved == true) _changed(ref);
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, HomeBanner banner) async {
    final ok = await confirmAction(
      context,
      title: 'Delete banner?',
      message:
          '"${banner.title}" will no longer show on the customer home screen.',
    );
    if (!ok) return;
    try {
      await ref.read(experienceRepositoryProvider).deleteBanner(banner.id);
      _changed(ref);
    } catch (error) {
      if (context.mounted) showErrorSnack(context, error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final banners = ref.watch(adminBannersProvider);
    return AdminScaffold(
      section: AdminSection.banners,
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('new-banner'),
        onPressed: () => _edit(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New banner'),
      ),
      body: SafeArea(
        child: AsyncView<List<HomeBanner>>(
          value: banners,
          loading: const ListSkeleton(),
          onRetry: () => ref.invalidate(adminBannersProvider),
          builder: (items) {
            if (items.isEmpty) {
              return const EmptyView(
                icon: Icons.view_carousel_outlined,
                message:
                    'No banners yet. Add one to promote an offer on the home screen.',
              );
            }
            return RefreshIndicator(
              onRefresh: () => ref.refresh(adminBannersProvider.future),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  for (final banner in items)
                    Card(
                      key: ValueKey('banner-${banner.id}'),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const Icon(Icons.view_carousel_outlined),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(banner.title,
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            if (!banner.isActive) ...[
                              const SizedBox(width: 8),
                              const InactiveBadge(),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          [
                            if (banner.subtitle != null) banner.subtitle!,
                            _destinationLabel(banner.destination),
                            'order ${banner.displayOrder}',
                          ].join(' - '),
                        ),
                        onTap: () => _edit(context, ref, banner),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ActiveSwitch(
                              key: ValueKey('banner-switch-${banner.id}'),
                              value: banner.isActive,
                              semanticLabel: 'Show "${banner.title}"',
                              onChanged: (value) async {
                                await ref
                                    .read(experienceRepositoryProvider)
                                    .saveBanner(
                                        banner.id, {'is_active': value});
                                _changed(ref);
                              },
                            ),
                            IconButton(
                              key: ValueKey('banner-delete-${banner.id}'),
                              tooltip: 'Delete',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(context, ref, banner),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BannerDialog extends ConsumerStatefulWidget {
  const _BannerDialog({this.banner});

  final HomeBanner? banner;

  @override
  ConsumerState<_BannerDialog> createState() => _BannerDialogState();
}

class _BannerDialogState extends ConsumerState<_BannerDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.banner?.title);
  late final _subtitle = TextEditingController(text: widget.banner?.subtitle);
  late final _cta = TextEditingController(text: widget.banner?.ctaLabel);
  late final _image = TextEditingController(text: widget.banner?.imageUrl);
  late final _order =
      TextEditingController(text: '${widget.banner?.displayOrder ?? 0}');
  late BannerDestination _destination =
      widget.banner?.destination ?? BannerDestination.services;
  bool _busy = false;
  String? _error;

  /// A banner that opens one service keeps that service; choosing which one is
  /// done on the server side for now, so its destination is not editable here.
  bool get _destinationLocked =>
      widget.banner?.destination == BannerDestination.service;

  @override
  void dispose() {
    for (final c in [_title, _subtitle, _cta, _image, _order]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _blankToNull(TextEditingController c) {
    final text = c.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'subtitle': _blankToNull(_subtitle),
      'cta_label': _blankToNull(_cta),
      'image_url': _blankToNull(_image),
      'display_order': int.tryParse(_order.text.trim()) ?? 0,
      if (!_destinationLocked) 'destination': _destination.name,
    };
    try {
      await ref
          .read(experienceRepositoryProvider)
          .saveBanner(widget.banner?.id, body);
      if (mounted) Navigator.of(context).pop(true);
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
    return AlertDialog(
      title: Text(widget.banner == null ? 'New banner' : 'Edit banner'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              TextFormField(
                key: const ValueKey('banner-title'),
                controller: _title,
                maxLength: 80,
                validator: (v) =>
                    Validators.requiredText(v, label: 'title', min: 1, max: 80),
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              TextFormField(
                key: const ValueKey('banner-subtitle'),
                controller: _subtitle,
                maxLength: 160,
                validator: (v) =>
                    Validators.optionalText(v, label: 'subtitle', max: 160),
                decoration:
                    const InputDecoration(labelText: 'Subtitle (optional)'),
              ),
              TextFormField(
                key: const ValueKey('banner-cta'),
                controller: _cta,
                maxLength: 30,
                validator: (v) =>
                    Validators.optionalText(v, label: 'button label', max: 30),
                decoration:
                    const InputDecoration(labelText: 'Button label (optional)'),
              ),
              TextFormField(
                key: const ValueKey('banner-image'),
                controller: _image,
                keyboardType: TextInputType.url,
                validator: (v) {
                  final text = (v ?? '').trim();
                  return text.isEmpty || text.startsWith('https://')
                      ? null
                      : 'The image link must start with https://';
                },
                decoration:
                    const InputDecoration(labelText: 'Image link (optional)'),
              ),
              const SizedBox(height: 8),
              if (_destinationLocked)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Opens one service (not changed here)'),
                )
              else
                DropdownButtonFormField<BannerDestination>(
                  key: const ValueKey('banner-destination'),
                  isExpanded: true,
                  initialValue: _destination,
                  decoration: const InputDecoration(labelText: 'Opens'),
                  items: [
                    for (final d in BannerDestination.values)
                      if (d != BannerDestination.service)
                        DropdownMenuItem(
                            value: d, child: Text(_destinationLabel(d))),
                  ],
                  onChanged: (d) =>
                      setState(() => _destination = d ?? _destination),
                ),
              TextFormField(
                key: const ValueKey('banner-order'),
                controller: _order,
                keyboardType: TextInputType.number,
                validator: Validators.displayOrder,
                decoration: const InputDecoration(labelText: 'Display order'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('banner-save'),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
