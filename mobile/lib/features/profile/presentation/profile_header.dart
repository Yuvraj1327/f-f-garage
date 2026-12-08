import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/widgets/brand_ui.dart';
import '../../auth/providers/auth_controller.dart';
import '../../home/presentation/home_style.dart';
import '../../notifications/presentation/notification_bell.dart';

/// Which of the two pages that share the profile header is showing.
enum ProfilePage { profile, garage }

/// The deep-blue top of the Profile and My Garage pages: the F&F lock-up and
/// the bell, the customer's picture (their initial), name, phone and an Edit
/// Profile button, with a faint scooter. Below it the "Profile | My Garage"
/// switch, which moves between the two pages.
class ProfileHeader extends ConsumerWidget {
  const ProfileHeader({super.key, required this.page});

  final ProfilePage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    final s = headerScale(context);
    final name = profile?.displayName ?? '';
    final phone = profile?.phone;
    final email = profile?.email;
    final lines = [
      if (phone != null && phone.isNotEmpty) phone,
      if ((phone == null || phone.isEmpty) && email != null && email.isNotEmpty)
        email,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          compact: true,
          bottomPadding: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 66 * s,
                    height: 66 * s,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: HomeColors.softBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: HomeColors.blue, width: 2.5),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                        style: TextStyle(
                          fontSize: 27 * s,
                          fontWeight: FontWeight.w800,
                          color: HomeColors.blue,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 14 * s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20 * s,
                            fontWeight: FontWeight.w800,
                            color: HomeColors.navy,
                          ),
                        ),
                        for (final line in lines)
                          Text(
                            line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5 * s,
                              color: const Color(0xFF475569),
                            ),
                          ),
                        SizedBox(height: 6 * s),
                        OutlinedButton.icon(
                          key: const ValueKey('edit-profile'),
                          onPressed: () => context.push(AppRoutes.profileEdit),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit Profile'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HomeColors.blue,
                            backgroundColor: Colors.white,
                            side: const BorderSide(
                                color: HomeColors.blue, width: 1.4),
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  NotificationBell(
                    style: headerCircleStyle(context, compact: true),
                    iconSize: 21 * s,
                    iconColor: HomeColors.navy,
                    dotBadge: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: _PageSwitch(page: page),
        ),
      ],
    );
  }
}

class _PageSwitch extends StatelessWidget {
  const _PageSwitch({required this.page});

  final ProfilePage page;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget tab(ProfilePage target, IconData icon, String label, String route) {
      final on = page == target;
      final fg = on ? Colors.white : (dark ? Colors.white : HomeColors.navy);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: ExcludeSemantics(
            child: Material(
              color: on ? HomeColors.blue : Colors.transparent,
              shape: const StadiumBorder(),
              elevation: on ? 3 : 0,
              shadowColor: const Color(0x331D4ED8),
              child: InkWell(
                key: ValueKey('page-${target.name}'),
                customBorder: const StadiumBorder(),
                onTap: on ? null : () => context.go(route),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 22, color: fg),
                        const SizedBox(width: 8),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1C1F24) : const Color(0xFFEAF1FC),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        children: [
          tab(ProfilePage.profile, Icons.person, 'Profile', AppRoutes.profile),
          tab(ProfilePage.garage, Icons.two_wheeler, 'My Garage',
              AppRoutes.vehicles),
        ],
      ),
    );
  }
}
