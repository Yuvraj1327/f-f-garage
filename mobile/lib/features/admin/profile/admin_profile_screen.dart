import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/content_width.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/providers/data_providers.dart';
import '../../auth/presentation/sign_out.dart';
import '../../auth/presentation/widgets/auth_widgets.dart';
import '../../auth/providers/auth_controller.dart';

/// The signed-in administrator's own account: who they are, the state of the
/// account, their name and mobile number (editable), password and sign-out.
/// Everything shown is the profile the server returned for this account.
class AdminProfileScreen extends ConsumerWidget {
  const AdminProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Profile')),
      body: SafeArea(
        child: profile == null
            ? const Center(child: CircularProgressIndicator())
            : ContentWidth(
                child: ListView(
                  key: const ValueKey('admin-profile'),
                  padding: const EdgeInsets.all(16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    _Header(profile: profile),
                    const SizedBox(height: 16),
                    _Details(profile: profile),
                    const SizedBox(height: 16),
                    _EditForm(key: ValueKey('edit-${profile.id}'), profile: profile),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ListTile(
                            key: const ValueKey('admin-profile-password'),
                            leading: const Icon(Icons.lock_outline),
                            title: const Text('Change password'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push(AppRoutes.settingsPassword),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            key: const ValueKey('admin-profile-settings'),
                            leading: const Icon(Icons.settings_outlined),
                            title: const Text('Settings'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.go(AppRoutes.settings),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      key: const ValueKey('admin-profile-signout'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.error,
                          width: 1.5,
                        ),
                      ),
                      onPressed: () => confirmSignOut(context, ref),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final name = profile.displayName;
    return Row(
      children: [
        ExcludeSemantics(
          child: CircleAvatar(
            radius: 34,
            backgroundColor: scheme.primaryContainer,
            child: Text(
              name.substring(0, 1).toUpperCase(),
              style: textTheme.headlineSmall
                  ?.copyWith(color: scheme.onPrimaryContainer),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                key: const ValueKey('admin-profile-name'),
                style: textTheme.titleLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  const _Pill(label: 'Administrator', icon: Icons.verified_user_outlined),
                  _Pill(
                    key: const ValueKey('admin-profile-status-pill'),
                    label: profile.isActive ? 'Active' : 'Disabled',
                    icon: profile.isActive
                        ? Icons.check_circle_outline
                        : Icons.block,
                    color: profile.isActive ? scheme.secondary : scheme.error,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.label, required this.icon, this.color});

  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelMedium
                ?.copyWith(color: tint, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final created = profile.createdAt;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Account details',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            _Row(label: 'Email', value: profile.email, keyName: 'email'),
            _Row(label: 'Mobile', value: profile.phone, keyName: 'phone'),
            const _Row(label: 'Role', value: 'Administrator', keyName: 'role'),
            _Row(
              label: 'Account status',
              value: profile.isActive ? 'Active' : 'Disabled',
              keyName: 'status',
            ),
            _Row(
              label: 'Member since',
              value: created == null ? null : formatDate(created.toLocal()),
              keyName: 'since',
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, required this.keyName});

  final String label;
  final String? value;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: textTheme.labelMedium),
          ),
          Expanded(
            child: Text(
              (value == null || value!.isEmpty) ? '-' : value!,
              key: ValueKey('admin-profile-$keyName'),
              style: textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditForm extends ConsumerStatefulWidget {
  const _EditForm({super.key, required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends ConsumerState<_EditForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  bool _busy = false;
  bool _saved = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.profile.fullName ?? '');
    _phone = TextEditingController(text: _digits(widget.profile.phone));
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// The field shows the 10 digits; "+91" is its prefix.
  static String _digits(String? stored) {
    if (stored == null) return '';
    return stored.startsWith('+91') ? stored.substring(3) : stored;
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final name = Validators.normalizeName(_name.text);
    final phone =
        _phone.text.trim().isEmpty ? null : Validators.normalizedMobile(_phone.text);
    // Only what changed is sent.
    final nameChanged = name != (widget.profile.fullName ?? '');
    final phoneChanged = phone != null && phone != widget.profile.phone;
    if (!nameChanged && !phoneChanged) {
      setState(() {
        _saved = false;
        _error = 'Nothing has changed.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _saved = false;
      _error = null;
    });
    try {
      final updated = await ref.read(profileRepositoryProvider).updateMyProfile(
            fullName: nameChanged ? name : null,
            phone: phoneChanged ? phone : null,
          );
      if (!mounted) return;
      ref.read(authControllerProvider.notifier).profileUpdated(updated);
      setState(() {
        _busy = false;
        _saved = true;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit profile', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              if (_error != null) MessageBanner(message: _error!),
              if (_saved)
                const MessageBanner(message: 'Profile updated.', isError: false),
              TextFormField(
                key: const ValueKey('admin-profile-name-field'),
                controller: _name,
                enabled: !_busy,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                validator: Validators.fullName,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('admin-profile-phone-field'),
                controller: _phone,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _save(),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? null : Validators.phone(v),
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  prefixText: '+91 ',
                ),
              ),
              const SizedBox(height: 16),
              BusyButton(label: 'Save changes', busy: _busy, onPressed: _save),
              const SizedBox(height: 8),
              Text(
                'Your email and role cannot be changed here.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
