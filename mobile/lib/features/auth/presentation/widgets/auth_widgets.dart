import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/widgets/brand_logo.dart';

/// Page frame shared by the signed-out screens: a soft blue background with a
/// wave across the top and the service banner along the bottom. The content is
/// scrollable (so the keyboard never hides the form), centred and
/// width-limited on large screens.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
    this.roleToggle,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  /// Optional "Customer | Driver & Admin" switch shown under the subtitle.
  final Widget? roleToggle;

  static const double _maxWidth = 420;

  /// Screen height from which the banner is pinned to the bottom.
  static const double _pinBannerFromHeight = 760;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final waveHeight = (width * 0.34).clamp(110.0, 200.0);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Ends on the banner's own top colour so the two meet without a seam.
          colors: [
            Color(0xFFEAF3FF),
            Color(0xFFF5F9FD),
            Color(0xFFF5F9FD),
            Color(0xFFCDE4FD),
          ],
          stops: [0, 0.35, 0.8, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: waveHeight,
            child: ExcludeSemantics(
              child: _fade(
                axis: Axis.vertical,
                fadeStart: false,
                child: Image.asset(
                  BrandAssets.authTopWave,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (context, error, stack) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            appBar: showBack
                ? AppBar(
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.white,
                  )
                : null,
            body: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, viewport) {
                  final form = Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: _maxWidth),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(child: BrandLogo(size: 120)),
                            const SizedBox(height: 12),
                            Text(
                              title,
                              style: textTheme.headlineMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              subtitle,
                              style: textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 20),
                            if (roleToggle != null) ...[
                              roleToggle!,
                              const SizedBox(height: 20),
                            ],
                            ...children,
                          ],
                        ),
                      ),
                    ),
                  );
                  const dismiss = ScrollViewKeyboardDismissBehavior.onDrag;
                  // Tall screen: the banner stays at the bottom and the form
                  // scrolls above it. Short screen (or keyboard open): the
                  // banner follows the form inside the scroll, so the form
                  // keeps all the room.
                  if (viewport.maxHeight >= _pinBannerFromHeight) {
                    return Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            keyboardDismissBehavior: dismiss,
                            child: form,
                          ),
                        ),
                        const _BottomBanner(),
                      ],
                    );
                  }
                  return SingleChildScrollView(
                    keyboardDismissBehavior: dismiss,
                    child: Column(children: [form, const _BottomBanner()]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The service banner at the foot of the page. It scales with the width and
/// is hidden if the picture is missing.
class _BottomBanner extends StatelessWidget {
  const _BottomBanner();

  /// The picture is shown this much wider than the screen; the empty margins
  /// at its left and right edge are cropped, the text and vehicles are not.
  static const double _zoom = 1.12;

  @override
  Widget build(BuildContext context) {
    final lift = 24 + MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: lift),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth * _zoom;
                return SizedBox(
                  width: box.maxWidth,
                  height: width / 3, // the picture is 3:1
                  child: _fade(
                    axis: Axis.vertical,
                    fadeStart: false,
                    fadeFrom: 0.88,
                    child: _fade(
                      axis: Axis.vertical,
                      child: _fade(
                        axis: Axis.horizontal,
                        child: ClipRect(
                          child: OverflowBox(
                            minWidth: width,
                            maxWidth: width,
                            child: Image.asset(
                              BrandAssets.authBottomBanner,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades the start (and, for horizontal, both ends) of [child] to transparent.
Widget _fade({
  required Axis axis,
  required Widget child,
  bool fadeStart = true,
  double fadeFrom = 0.55,
}) {
  final vertical = axis == Axis.vertical;
  return ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (bounds) => LinearGradient(
      begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
      end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
      colors: vertical
          ? (fadeStart
              ? const [Color(0x00FFFFFF), Color(0xFFFFFFFF)]
              : const [Color(0xFFFFFFFF), Color(0x00FFFFFF)])
          : const [
              Color(0x00FFFFFF),
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0x00FFFFFF),
            ],
      stops: vertical
          ? (fadeStart ? const [0, 0.22] : [fadeFrom, 1])
          : const [0, 0.06, 0.94, 1],
    ).createShader(bounds),
    child: child,
  );
}

/// "Customer | Driver & Admin" switch at the top of the sign-in screens.
/// Tapping the other side opens that sign-in.
class AuthRoleToggle extends StatelessWidget {
  const AuthRoleToggle(
      {super.key, required this.staffSelected, this.enabled = true});

  final bool staffSelected;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142563EB),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _Segment(
              key: const ValueKey('customer-tab'),
              label: 'Customer',
              icon: Icons.person_outline,
              selected: !staffSelected,
              onTap: enabled && staffSelected
                  ? () => context.go(AppRoutes.login)
                  : null,
            ),
          ),
          Expanded(
            child: _Segment(
              key: const ValueKey('staff-login-link'),
              label: 'Driver & Admin',
              icon: Icons.engineering_outlined,
              selected: staffSelected,
              onTap: enabled && !staffSelected
                  ? () => context.go(AppRoutes.staffLogin)
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(color: color),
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

/// A password box with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.validator,
    this.textInputAction = TextInputAction.done,
    this.autofillHints = const [AutofillHints.password],
    this.onSubmitted,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String> validator;
  final TextInputAction textInputAction;
  final Iterable<String> autofillHints;
  final VoidCallback? onSubmitted;
  final bool enabled;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      enabled: widget.enabled,
      obscureText: _obscured,
      enableSuggestions: false,
      autocorrect: false,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _obscured ? 'Show password' : 'Hide password',
          icon: Icon(_obscured ? Icons.visibility : Icons.visibility_off),
          onPressed: () => setState(() => _obscured = !_obscured),
        ),
      ),
    );
  }
}

/// An inline message above the form: an error, or an informational notice.
class MessageBanner extends StatelessWidget {
  const MessageBanner({super.key, required this.message, this.isError = true});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background =
        isError ? scheme.errorContainer : scheme.secondaryContainer;
    final foreground =
        isError ? scheme.onErrorContainer : scheme.onSecondaryContainer;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.info_outline,
              color: foreground,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: TextStyle(color: foreground)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A filled button that shows a spinner and ignores taps while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
    this.trailingIcon,
    this.leadingIcon,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  /// Optional icon before the label (e.g. a tick on "Publish").
  final IconData? leadingIcon;

  /// Optional icon after the label (the sign-in arrow).
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : trailingIcon == null && leadingIcon == null
              ? Text(label)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leadingIcon != null) ...[
                      Icon(leadingIcon, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: Text(label)),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 8),
                      Icon(trailingIcon, size: 20),
                    ],
                  ],
                ),
    );
  }
}
