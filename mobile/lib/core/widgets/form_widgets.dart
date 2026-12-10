import 'package:flutter/material.dart';

import '../../features/auth/presentation/widgets/auth_widgets.dart'
    show BusyButton, MessageBanner;
import 'async_view.dart';

/// Page frame for the admin forms: scrolls (so the keyboard never hides a
/// field), shows an inline error, and has one Save button that spins while the
/// request runs.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.formKey,
    required this.busy,
    required this.onSave,
    required this.children,
    this.error,
    this.saveLabel = 'Save',
    this.actions,
    this.header,
    this.saveIcon,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final bool busy;
  final VoidCallback onSave;
  final List<Widget> children;
  final String? error;
  final String saveLabel;
  final List<Widget>? actions;

  /// Optional banner above the fields (title, subtitle, picture).
  final Widget? header;

  /// Optional icon before the Save label.
  final IconData? saveIcon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: ListView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (header != null) ...[header!, const SizedBox(height: 16)],
                  if (error != null) MessageBanner(message: error!),
                  ...children,
                  const SizedBox(height: 24),
                  BusyButton(
                    label: saveLabel,
                    busy: busy,
                    onPressed: onSave,
                    leadingIcon: saveIcon,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A spacing helper between form fields.
const SizedBox fieldGap = SizedBox(height: 16);

/// A Switch that runs an async change, disables itself meanwhile and reports a
/// failure in a snack bar (the caller refreshes the data on success).
class ActiveSwitch extends StatefulWidget {
  const ActiveSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel = 'Active',
  });

  final bool value;
  final Future<void> Function(bool value) onChanged;
  final String semanticLabel;

  @override
  State<ActiveSwitch> createState() => _ActiveSwitchState();
}

class _ActiveSwitchState extends State<ActiveSwitch> {
  bool _busy = false;

  Future<void> _change(bool value) async {
    setState(() => _busy = true);
    try {
      await widget.onChanged(value);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(errorMessage(error))));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      child: Switch(
        value: widget.value,
        onChanged: _busy ? null : _change,
      ),
    );
  }
}

/// Small label for things that are switched off.
class InactiveBadge extends StatelessWidget {
  const InactiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text('Inactive', style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

/// A titled card for a group of related form fields: a round icon, the title
/// and a one-line hint on a tinted strip, then the fields below it.
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F2563EB),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(icon, size: 20, color: scheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (subtitle != null)
                        Text(subtitle!, style: textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two form fields side by side (they share the width equally).
class FieldPair extends StatelessWidget {
  const FieldPair({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }
}

/// The banner at the top of a long admin form: a title and a hint over a soft
/// blue wave.
class FormHeader extends StatelessWidget {
  const FormHeader({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: Image.asset(
                'assets/images/auth_top_wave.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (context, error, stack) =>
                    const SizedBox.shrink(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
