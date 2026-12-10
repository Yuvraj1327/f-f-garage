import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/image_picker_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/providers/data_providers.dart';
import '../../auth/providers/auth_controller.dart';

/// True while a photo is being uploaded or removed (every avatar shows it).
final profilePhotoBusyProvider = StateProvider<bool>((ref) => false);

enum _PhotoAction { view, camera, gallery, remove }

/// Customers and administrators manage their own photo. A driver's details
/// (photo included) are managed by the garage, like their name.
bool canEditProfilePhoto(UserProfile? profile) =>
    profile != null &&
    (profile.role == UserRole.customer || profile.role == UserRole.admin);

/// The signed-in person's picture with a small camera badge. Tapping it opens
/// the photo menu: view, take a photo, choose from the gallery, remove.
class ProfilePhotoAvatar extends ConsumerWidget {
  const ProfilePhotoAvatar({
    super.key,
    this.radius = 34,
    this.backgroundColor,
    this.foregroundColor,
    this.border,
  });

  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    final busy = ref.watch(profilePhotoBusyProvider);
    final scheme = Theme.of(context).colorScheme;
    final avatar = UserAvatar(
      name: profile?.displayName ?? '',
      imageUrl: profile?.avatarUrl,
      radius: radius,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      border: border,
    );
    if (!canEditProfilePhoto(profile)) return avatar;

    final badge = (radius * 0.6).clamp(22.0, 30.0);
    return Semantics(
      button: true,
      label: 'Profile photo. Double tap to change.',
      child: ExcludeSemantics(
        child: GestureDetector(
          key: const ValueKey('profile-photo'),
          behavior: HitTestBehavior.opaque,
          onTap: busy ? null : () => showProfilePhotoMenu(context, ref),
          child: SizedBox(
            width: radius * 2 + badge * 0.25,
            height: radius * 2 + badge * 0.25,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(left: 0, top: 0, child: avatar),
                if (busy)
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      key: const ValueKey('profile-photo-busy'),
                      width: radius * 2,
                      height: radius * 2,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x88000000),
                      ),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: radius * 0.7,
                        height: radius * 0.7,
                        child: const CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: badge,
                    height: badge,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.surface, width: 2),
                    ),
                    child: Icon(Icons.photo_camera,
                        size: badge * 0.55, color: scheme.onPrimary),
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

/// The photo menu. Also usable on its own (for example from a button).
Future<void> showProfilePhotoMenu(BuildContext context, WidgetRef ref) async {
  final profile = ref.read(authControllerProvider).profile;
  if (!canEditProfilePhoto(profile)) return;
  final hasPhoto = (profile?.avatarUrl ?? '').isNotEmpty;
  final action = await showModalBottomSheet<_PhotoAction>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Column(
        key: const ValueKey('photo-menu'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Profile photo',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          if (hasPhoto)
            ListTile(
              key: const ValueKey('photo-view'),
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('View photo'),
              onTap: () => Navigator.of(context).pop(_PhotoAction.view),
            ),
          ListTile(
            key: const ValueKey('photo-camera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.camera),
          ),
          ListTile(
            key: const ValueKey('photo-gallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title:
                Text(hasPhoto ? 'Choose a new photo' : 'Choose from gallery'),
            onTap: () => Navigator.of(context).pop(_PhotoAction.gallery),
          ),
          if (hasPhoto)
            ListTile(
              key: const ValueKey('photo-remove'),
              leading: Icon(Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error),
              title: Text('Remove photo',
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case _PhotoAction.view:
      await _viewPhoto(context, ref);
    case _PhotoAction.camera:
      await _pickAndUpload(context, ref, PickSource.camera);
    case _PhotoAction.gallery:
      await _pickAndUpload(context, ref, PickSource.gallery);
    case _PhotoAction.remove:
      await _remove(context, ref);
  }
}

Future<void> _viewPhoto(BuildContext context, WidgetRef ref) {
  final profile = ref.read(authControllerProvider).profile;
  final url = profile?.avatarUrl;
  if (url == null || url.isEmpty) return Future.value();
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.network(
                  url,
                  key: const ValueKey('photo-full'),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => const Text(
                    'The photo could not be loaded.',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                key: const ValueKey('photo-close'),
                tooltip: 'Close',
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _pickAndUpload(
    BuildContext context, WidgetRef ref, PickSource source) async {
  final PickedImage? picked;
  try {
    picked = await ref.read(imagePickerServiceProvider).pick(source);
  } catch (_) {
    if (context.mounted) {
      showSnack(
        context,
        source == PickSource.camera
            ? 'Could not open the camera. Check the app\'s camera permission.'
            : 'Could not open your photos. Check the app\'s photo permission.',
      );
    }
    return;
  }
  if (picked == null || !context.mounted) return; // backed out
  final problem = checkPicture(picked);
  if (problem != null) {
    showSnack(context, problem);
    return;
  }
  await _run(
    context,
    ref,
    () => ref.read(profileRepositoryProvider).uploadMyPhoto(picked!),
    'Profile photo updated.',
  );
}

Future<void> _remove(BuildContext context, WidgetRef ref) async {
  final sure = await confirmAction(
    context,
    title: 'Remove photo?',
    message: 'Your profile will show your initial again.',
    confirmLabel: 'Remove',
  );
  if (!sure || !context.mounted) return;
  await _run(
    context,
    ref,
    () => ref.read(profileRepositoryProvider).removeMyPhoto(),
    'Profile photo removed.',
  );
}

Future<void> _run(
  BuildContext context,
  WidgetRef ref,
  Future<UserProfile> Function() action,
  String success,
) async {
  final busy = ref.read(profilePhotoBusyProvider.notifier);
  // The messenger is taken now: the screen may be gone when the call returns.
  final messenger = ScaffoldMessenger.maybeOf(context);
  busy.state = true;
  try {
    final updated = await action();
    ref.read(authControllerProvider.notifier).profileUpdated(updated);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(success)));
  } on ApiException catch (error) {
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error.message)));
  } finally {
    busy.state = false;
  }
}
