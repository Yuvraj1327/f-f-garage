import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/preferences/app_preferences.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/settings_group.dart';
import '../../auth/presentation/sign_out.dart';
import '../../auth/providers/auth_controller.dart';
import 'profile_header.dart';

/// The customer's Profile tab: who they are, then every account setting in
/// labelled groups. Support and Settings live here, not in the bottom bar.
class CustomerProfileScreen extends ConsumerWidget {
  const CustomerProfileScreen({super.key});

  static String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System default';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    final theme = ref.watch(themeModeProvider);
    return Scaffold(
      bottomNavigationBar: navFor(ref, NavTab.profile),
      body: profile == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const ProfileHeader(page: ProfilePage.profile),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(title: 'My Account'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-edit'),
                            icon: Icons.person_outline,
                            title: 'Profile information',
                            subtitle: 'Name, mobile number and email',
                            onTap: () => context.push(AppRoutes.profileEdit),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-password'),
                            icon: Icons.lock_outline,
                            title: 'Change password',
                            onTap: () =>
                                context.push(AppRoutes.settingsPassword),
                          ),
                        ]),
                        const SectionHeader(title: 'My Garage'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-vehicles'),
                            icon: Icons.two_wheeler_outlined,
                            title: 'Manage vehicles',
                            subtitle:
                                'Add, edit or remove your bike or scooter',
                            onTap: () => context.go(AppRoutes.vehicles),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-reminders'),
                            icon: Icons.event_repeat_outlined,
                            title: 'Maintenance reminders',
                            onTap: () => context.push(AppRoutes.reminders),
                          ),
                        ]),
                        const SectionHeader(title: 'Payments'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-payments'),
                            icon: Icons.account_balance_wallet_outlined,
                            title: 'Payment history',
                            onTap: () => context.push(AppRoutes.paymentHistory),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-invoices'),
                            icon: Icons.receipt_long_outlined,
                            title: 'Digital invoices',
                            onTap: () => context.push(AppRoutes.invoices),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-offers'),
                            icon: Icons.local_offer_outlined,
                            title: 'Offers & coupons',
                            onTap: () => context.push(AppRoutes.offers),
                          ),
                        ]),
                        const SectionHeader(title: 'Preferences'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-addresses'),
                            icon: Icons.place_outlined,
                            title: 'Saved addresses',
                            onTap: () => context.push(AppRoutes.addresses),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-notifications'),
                            icon: Icons.notifications_outlined,
                            title: 'Notifications',
                            subtitle: 'Badge and live updates',
                            onTap: () => context.push(AppRoutes.settings),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-theme'),
                            icon: Icons.palette_outlined,
                            title: 'Theme',
                            subtitle: _themeLabel(theme),
                            onTap: () => context.push(AppRoutes.settings),
                          ),
                        ]),
                        const SectionHeader(title: 'Help & Support'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-support'),
                            icon: Icons.support_agent_outlined,
                            title: 'Contact the garage',
                            subtitle: 'Call, WhatsApp or email us',
                            onTap: () => context.push(AppRoutes.support),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-faqs'),
                            icon: Icons.help_outline,
                            title: 'FAQs',
                            onTap: () => context.push(AppRoutes.faqs),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-report'),
                            icon: Icons.flag_outlined,
                            title: 'Report an issue',
                            onTap: () => context.push(AppRoutes.reportIssue),
                          ),
                        ]),
                        const SectionHeader(title: 'Legal'),
                        SettingsGroup(children: [
                          SettingsNavTile(
                            key: const ValueKey('profile-privacy'),
                            icon: Icons.privacy_tip_outlined,
                            title: 'Privacy Policy',
                            onTap: () =>
                                context.push(AppRoutes.settingsPrivacy),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-terms'),
                            icon: Icons.description_outlined,
                            title: 'Terms and Conditions',
                            onTap: () => context.push(AppRoutes.settingsTerms),
                          ),
                          SettingsNavTile(
                            key: const ValueKey('profile-refund'),
                            icon: Icons.assignment_return_outlined,
                            title: 'Refund and Cancellation Policy',
                            onTap: () =>
                                context.push(AppRoutes.settingsRefundPolicy),
                          ),
                        ]),
                        const SizedBox(height: 20),
                        OutlinedButton.icon(
                          key: const ValueKey('profile-logout'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).colorScheme.error,
                            side: BorderSide(
                              color: Theme.of(context).colorScheme.error,
                              width: 1.5,
                            ),
                          ),
                          onPressed: () => confirmSignOut(context, ref),
                          icon: const Icon(Icons.logout),
                          label: const Text('Logout'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
