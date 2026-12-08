import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/preferences/app_preferences.dart';
import '../data/models/enums.dart';
import '../features/admin/presentation/admin_navigation.dart';
import '../features/auth/providers/auth_controller.dart';
import 'responsive_shell.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class FfGarageApp extends ConsumerWidget {
  const FfGarageApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final isAdmin = ref.watch(
      authControllerProvider.select((s) => s.profile?.role == UserRole.admin),
    );
    return MaterialApp.router(
      title: 'F&F Two Wheeler Garage',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // Light unless the user chose Dark or System Default in Settings.
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      builder: (context, child) {
        final content = child ?? const SizedBox.shrink();
        if (!isAdmin) return ResponsiveShell(child: content);
        // Admin screens with the sidebar use the whole window; follow the route.
        return _AdminAwareShell(router: router, child: content);
      },
    );
  }
}

/// [ResponsiveShell] for a signed-in admin: whole window on the sidebar screens,
/// readable width elsewhere. It follows the route as it changes.
class _AdminAwareShell extends StatefulWidget {
  const _AdminAwareShell({required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  State<_AdminAwareShell> createState() => _AdminAwareShellState();
}

class _AdminAwareShellState extends State<_AdminAwareShell> {
  String _path = '';

  @override
  void initState() {
    super.initState();
    _path = _currentPath(widget.router);
    widget.router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  void _routeChanged() {
    final path = _currentPath(widget.router);
    if (path == _path) return;
    _path = path;
    // The router can announce a change while a frame is being built; rebuilding
    // then is not allowed, so wait until the frame is done.
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      if (mounted) setState(() {});
    } else {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) => ResponsiveShell(
        fullWidth: isAdminShellPath(_path),
        child: widget.child,
      );
}

/// The path of the page on top (a pushed page included).
String _currentPath(GoRouter router) {
  final matches = router.routerDelegate.currentConfiguration;
  return matches.isEmpty ? '' : matches.last.matchedLocation;
}
