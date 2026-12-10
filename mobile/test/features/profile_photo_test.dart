import 'dart:typed_data';

import 'package:ff_garage/app/router/app_routes.dart';
import 'package:ff_garage/core/media/image_picker_service.dart';
import 'package:ff_garage/core/widgets/user_avatar.dart';
import 'package:ff_garage/data/models/enums.dart';
import 'package:ff_garage/data/models/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/booking_journey.dart';
import '../support/fakes.dart' show forbiddenError, networkError;
import '../support/pump_app.dart';

final Uint8List _jpeg =
    Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(64, 0)]);
final Uint8List _gif =
    Uint8List.fromList([0x47, 0x49, 0x46, 0x38, ...List.filled(64, 0)]);

PickedImage _picked([Uint8List? bytes]) =>
    PickedImage(bytes: bytes ?? _jpeg, name: 'me.jpg');

Future<AppHarness> _open(WidgetTester tester, UserRole role,
    {String route = AppRoutes.settings}) async {
  useTallScreen(tester, height: 3000);
  final harness = AppHarness(role: role);
  await harness.pump(tester);
  goTo(tester, route);
  await tester.pumpAndSettle();
  return harness;
}

Finder get _avatar => find.byKey(const ValueKey('profile-photo'));

String? _shownUrl(WidgetTester tester) => tester
    .widgetList<UserAvatar>(find.byType(UserAvatar))
    .map((a) => a.imageUrl)
    .whereType<String>()
    .firstOrNull;

void main() {
  group('upload and change', () {
    for (final role in [UserRole.customer, UserRole.admin]) {
      testWidgets('a ${role.name} sees the letter, then picks from the gallery',
          (tester) async {
        final harness = await _open(tester, role);
        expect(_avatar, findsOneWidget);
        expect(_shownUrl(tester), isNull);

        await tapKey(tester, 'profile-photo');
        // Nothing to view or remove yet.
        expect(find.byKey(const ValueKey('photo-camera')), findsOneWidget);
        expect(find.byKey(const ValueKey('photo-gallery')), findsOneWidget);
        expect(find.byKey(const ValueKey('photo-view')), findsNothing);
        expect(find.byKey(const ValueKey('photo-remove')), findsNothing);

        harness.imagePicker.queue.add(_picked());
        await tapKey(tester, 'photo-gallery');

        expect(harness.imagePicker.sources, [PickSource.gallery]);
        expect(harness.profileRepo.uploadedPhotos, hasLength(1));
        expect(harness.profileRepo.uploadedPhotos.single.bytes, _jpeg);
        expect(find.text('Profile photo updated.'), findsOneWidget);
        expect(_shownUrl(tester), contains('profile-photos'));
        expect(find.byKey(const ValueKey('profile-photo-busy')), findsNothing);
      });
    }

    testWidgets('the camera is used when asked, and a new photo replaces it',
        (tester) async {
      final harness = await _open(tester, UserRole.customer);
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-camera');
      expect(harness.imagePicker.sources, [PickSource.camera]);
      final first = _shownUrl(tester);

      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      expect(find.text('Choose a new photo'), findsOneWidget);
      await tapKey(tester, 'photo-gallery');
      expect(harness.profileRepo.uploadedPhotos, hasLength(2));
      expect(_shownUrl(tester), isNot(first));
    });

    testWidgets('backing out of the picker changes nothing', (tester) async {
      final harness = await _open(tester, UserRole.customer);
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery'); // the queue is empty: backed out
      expect(harness.profileRepo.uploadedPhotos, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
        'a file that is not a JPG, PNG or WebP is refused before upload',
        (tester) async {
      final harness = await _open(tester, UserRole.customer);
      harness.imagePicker.queue.add(_picked(_gif));
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      expect(find.text('Use a JPG, PNG or WebP picture.'), findsOneWidget);
      expect(harness.profileRepo.uploadedPhotos, isEmpty);
      expect(_shownUrl(tester), isNull);
    });

    testWidgets('a picture over 5 MB is refused before upload', (tester) async {
      final harness = await _open(tester, UserRole.customer);
      final big = Uint8List.fromList(
          [0xFF, 0xD8, 0xFF, ...List.filled(maxPictureBytes + 1, 0)]);
      harness.imagePicker.queue.add(_picked(big));
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      expect(find.textContaining('too large'), findsOneWidget);
      expect(harness.profileRepo.uploadedPhotos, isEmpty);
    });

    testWidgets('a denied camera permission explains what to do',
        (tester) async {
      final harness = await _open(tester, UserRole.customer);
      harness.imagePicker.failWith = Exception('camera_access_denied');
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-camera');
      expect(find.textContaining('camera permission'), findsOneWidget);
      expect(harness.profileRepo.uploadedPhotos, isEmpty);
    });

    testWidgets('a server error is shown and the photo stays as it was',
        (tester) async {
      final harness = await _open(tester, UserRole.customer);
      harness.profileRepo.error = networkError;
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      expect(find.text('Unable to reach the server.'), findsOneWidget);
      expect(_shownUrl(tester), isNull);
      expect(find.byKey(const ValueKey('profile-photo-busy')), findsNothing);
    });

    testWidgets('the server refusing the photo is shown', (tester) async {
      final harness = await _open(tester, UserRole.customer);
      harness.profileRepo.error = forbiddenError;
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      expect(find.text(forbiddenError.message), findsOneWidget);
    });
  });

  group('view and remove', () {
    Future<AppHarness> openWithPhoto(WidgetTester tester, UserRole role) async {
      final harness = await _open(tester, role);
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      return harness;
    }

    testWidgets('View photo shows it large and can be closed', (tester) async {
      await openWithPhoto(tester, UserRole.customer);
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-view');
      expect(find.byKey(const ValueKey('photo-full')), findsOneWidget);
      await tapKey(tester, 'photo-close');
      expect(find.byKey(const ValueKey('photo-full')), findsNothing);
    });

    testWidgets('Remove asks first, then clears the photo', (tester) async {
      final harness = await openWithPhoto(tester, UserRole.admin);
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-remove');
      expect(find.text('Remove photo?'), findsOneWidget);

      await tapText(tester, 'Cancel');
      expect(harness.profileRepo.photoRemovals, 0);
      expect(_shownUrl(tester), isNotNull);

      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-remove');
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();
      expect(harness.profileRepo.photoRemovals, 1);
      expect(_shownUrl(tester), isNull);
      expect(find.text('Profile photo removed.'), findsOneWidget);
    });
  });

  group('where the photo appears', () {
    testWidgets('customer: header, edit screen and settings', (tester) async {
      final harness =
          await _open(tester, UserRole.customer, route: AppRoutes.profile);
      expect(_avatar, findsOneWidget); // the blue profile header
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      final url = _shownUrl(tester);
      expect(url, isNotNull);

      goTo(tester, AppRoutes.profileEdit);
      await tester.pumpAndSettle();
      expect(_avatar, findsOneWidget);
      expect(_shownUrl(tester), url);
    });

    testWidgets('admin: profile page and the top bar', (tester) async {
      final harness =
          await _open(tester, UserRole.admin, route: AppRoutes.profile);
      expect(find.byKey(const ValueKey('admin-profile')), findsOneWidget);
      harness.imagePicker.queue.add(_picked());
      await tapKey(tester, 'profile-photo');
      await tapKey(tester, 'photo-gallery');
      expect(find.text('Profile photo updated.'), findsOneWidget);

      goTo(tester, AppRoutes.adminHome);
      await tester.pumpAndSettle();
      final menu = find.byKey(const ValueKey('admin-profile-menu'));
      expect(
        find.descendant(of: menu, matching: find.byType(UserAvatar)),
        findsOneWidget,
      );
      final avatar = tester.widget<UserAvatar>(
          find.descendant(of: menu, matching: find.byType(UserAvatar)));
      expect(avatar.imageUrl, contains('profile-photos'));
    });

    testWidgets('a driver has no photo controls (the garage manages drivers)',
        (tester) async {
      await _open(tester, UserRole.driver);
      expect(_avatar, findsNothing);
      expect(find.byType(UserAvatar), findsWidgets);
    });
  });

  group('the avatar itself', () {
    testWidgets('shows the initial, or ? when there is no name',
        (tester) async {
      Future<void> show(String name, [String? url]) => tester.pumpWidget(
            MaterialApp(
              home: Scaffold(body: UserAvatar(name: name, imageUrl: url)),
            ),
          );
      await show('asha');
      expect(find.text('A'), findsOneWidget);
      await show('  ');
      expect(find.text('?'), findsOneWidget);
      await show('Ravi', 'https://storage.test/p.jpg');
      expect(find.byKey(const ValueKey('user-avatar-image')), findsOneWidget);
      // The initial stays underneath in case the picture cannot load.
      expect(find.text('R'), findsOneWidget);
    });
  });

  group('profile model', () {
    test('reads avatar_url from the server and can clear it', () {
      final profile = UserProfile.fromJson({
        'id': 'abc',
        'role': 'customer',
        'is_active': true,
        'avatar_url': 'https://x.test/a.jpg',
      });
      expect(profile.avatarUrl, 'https://x.test/a.jpg');
      // Editing the name keeps the photo; clearing removes only the photo.
      expect(profile.copyWith(fullName: 'New').avatarUrl, profile.avatarUrl);
      expect(profile.copyWith(clearAvatar: true).avatarUrl, isNull);
      // No photo yet: the field is simply null.
      expect(
        UserProfile.fromJson(
            {'id': 'abc', 'role': 'admin', 'is_active': true}).avatarUrl,
        isNull,
      );
    });
  });
}
