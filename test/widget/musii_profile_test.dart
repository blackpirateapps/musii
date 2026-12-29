import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/result/result.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/data/jam_transport.dart';
import 'package:musii/features/jam/presentation/jam_sheet.dart';
import 'package:musii/features/last_fm/presentation/providers/last_fm_providers.dart';
import 'package:musii/features/musii_profile/data/musii_account_controller.dart';
import 'package:musii/features/musii_profile/domain/musii_profile.dart';
import 'package:musii/features/musii_profile/presentation/musii_avatar.dart';
import 'package:musii/features/musii_profile/presentation/musii_profile_page.dart';
import 'package:musii/features/musii_profile/presentation/musii_profile_providers.dart';
import 'package:musii/features/settings/presentation/pages/settings_page.dart';

typedef _Reply = Result<ProfileJson, AppFailure>;

const _profile = MusiiProfile(
  userId: '475eb8de-b64c-4827-a7d9-a52a394068a5',
  displayName: 'সুদীপ',
  username: 'sudip_sync',
  hasAvatar: false,
  avatarRevision: 0,
  profileRevision: 1,
);

ProfileJson _session({bool hasPassword = false}) => {
  'token': 'H' * 43,
  'profile': {..._profile.toJson(), 'hasPassword': hasPassword},
};

class _Api implements MusiiProfileRepository {
  final calls = <ProfileOperation>[];
  bool supported = true;
  bool hasPassword = false;
  FutureOr<_Reply> Function(ProfileOperation, ProfileJson?)? reply;

  @override
  Future<_Reply> request(
    ProfileOperation operation, {
    String? token,
    ProfileJson? data,
    Uint8List? image,
  }) async {
    calls.add(operation);
    return switch (operation) {
      ProfileOperation.capabilities => Result.success({
        'musiiProfiles': supported,
      }),
      ProfileOperation.renew => Result.success(
        _session(hasPassword: hasPassword),
      ),
      ProfileOperation.link => const Result.success({'linked': true}),
      _ =>
        await reply?.call(operation, data) ??
            const Result.failure(NetworkFailure('Try again.')),
    };
  }

  @override
  Uri avatarUri(MusiiProfile profile) =>
      Uri.parse('https://test.invalid${profile.avatarPath}');

  @override
  void close() {}
}

class _Jam extends Mock implements JamController {}

class _CancelledPicker extends ImagePickerPlatform {
  int selections = 0;
  bool? requestedMetadata;

  @override
  Future<LostDataResponse> getLostData() async => LostDataResponse.empty();

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    selections++;
    requestedMetadata = options.requestFullMetadata;
    return null;
  }
}

class _SlowStorage extends InMemoryCredentialStore {
  final ready = Completer<String?>();

  @override
  Future<String?> read(String key) =>
      key == MusiiAccountController.storageKey ? ready.future : super.read(key);
}

Future<void> _page(
  WidgetTester tester,
  MusiiAccountController controller, {
  Brightness brightness = Brightness.dark,
  double scale = 1,
  Future<bool> Function()? leaveJam,
  String? jamNotice,
}) async {
  await tester.pumpWidget(
    CupertinoApp(
      theme: CupertinoThemeData(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: MusiiProfilePage(
        account: controller,
        leaveJam: leaveJam ?? () async => true,
        jamNotice: () => jamNotice,
      ),
    ),
  );
}

InMemoryCredentialStore _saved({bool hasPassword = false}) =>
    InMemoryCredentialStore({
      MusiiAccountController.storageKey: jsonEncode(
        _session(hasPassword: hasPassword),
      ),
    });

void main() {
  test(
    'validates international names and chooses a full meaningful grapheme',
    () {
      expect(validateProfileName('  李小龍  '), isNull);
      expect(validateProfileName('می‌نا'), isNull);
      expect(validateProfileName('🎧'), isNull);
      for (final bad in [
        '',
        '   ',
        'name\u202e',
        '\u200d',
        'a' * 25,
        'a\u0000b',
      ]) {
        expect(
          validateProfileName(bad),
          isNotNull,
          reason: 'rejected display name',
        );
      }
      expect(avatarInitial(' · أمينة'), 'أ');
      expect(avatarInitial('👩🏽‍🎤 music'), '👩🏽‍🎤');
      expect(avatarInitial('...'), isNull);
      expect(normalizeMusiiUsername(' @SUDIP_42 '), 'sudip_42');
      expect(validateMusiiUsername('@support'), isNotNull);
      expect(
        validateMusiiPassword('Long passphrase ♫', newPassword: true),
        isNull,
      );
    },
  );

  test('persisted provisioning survives a lost response and restart', () async {
    final store = InMemoryCredentialStore();
    final api = _Api();
    final original = MusiiAccountController(api, store);
    final firstRequest = Completer<String>();
    api.reply = (operation, data) async {
      expect(operation, ProfileOperation.provision);
      final pending = jsonDecode(
        (await store.read('musii.profile.setup.v1'))!,
      ) as ProfileJson;
      expect(pending['intent'], data!['intent']);
      firstRequest.complete(data['intent'] as String);
      return const Result.failure(NetworkFailure('Response lost.'));
    };
    await original.restore();
    expect(api.calls, isEmpty);
    const room = ProfileRoomAccess('room', 'room-credential');
    original.attachRoom(room);
    final intent = await firstRequest.future;
    await Future<void>.delayed(Duration.zero);
    expect(original.profile, isNull);
    expect(original.setupPending, isTrue);
    original.dispose();

    final retried = _Api()
      ..reply = (operation, data) {
        expect(operation, ProfileOperation.provision);
        expect(data!['intent'], intent);
        return Result.success(_session());
      };
    final restored = MusiiAccountController(retried, store);
    addTearDown(restored.dispose);
    await restored.restore();
    restored.attachRoom(room);
    await restored.retrySetup();
    expect(restored.profile?.userId, _profile.userId);
    expect(restored.setupPending, isFalse);
    final stored = jsonDecode(
      (await store.read(MusiiAccountController.storageKey))!,
    ) as ProfileJson;
    expect(stored['token'], 'H' * 43);
    expect(retried.calls, contains(ProfileOperation.link));
  });

  test('a disabled Worker retains existing credentials and a music-only listener is never provisioned', () async {
    final store = _saved();
    final api = _Api()..supported = false;
    final controller = MusiiAccountController(api, store);
    addTearDown(controller.dispose);
    await controller.restore();
    await controller.refresh();
    expect(controller.supported, isFalse);
    expect(controller.profile?.username, _profile.username);
    expect(controller.admissionToken, isNull);
    expect(api.calls, [ProfileOperation.capabilities]);
    expect(await store.read(MusiiAccountController.storageKey), isNotNull);
  });

  test('a corrupt session stays in recovery until the listener chooses a new profile', () async {
    final storage = InMemoryCredentialStore({
      MusiiAccountController.storageKey: 'corrupt',
    });
    final controller = MusiiAccountController(_Api(), storage);
    addTearDown(controller.dispose);
    await controller.restore();
    expect(controller.needsSignIn, isTrue);
    expect(controller.storageReady, isFalse);
    await controller.allowNewProfile();
    expect(controller.needsSignIn, isFalse);
    expect(controller.storageReady, isTrue);
    expect(await storage.read(MusiiAccountController.storageKey), isNull);
  });

  testWidgets('Settings opens the signed-out profile and sign-in form', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final controller = MusiiAccountController(
      _Api(),
      InMemoryCredentialStore(),
    );
    addTearDown(controller.dispose);
    await controller.restore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          lastFmAccountProvider.overrideWith((_) => Stream.value(null)),
          musiiAccountProvider.overrideWithValue(controller),
        ],
        child: const CupertinoApp(home: SettingsPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Musii Profile'));
    await tester.pumpAndSettle();
    expect(find.text('You’re signed out'), findsOneWidget);
    await tester.tap(find.widgetWithText(CupertinoButton, 'Sign In').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(CupertinoTextField, 'Username'), findsOneWidget);
    expect(find.text('Show password'), findsOneWidget);
  });

  testWidgets('shows a loading state until the cached profile restores', (
    tester,
  ) async {
    final storage = _SlowStorage();
    final controller = MusiiAccountController(_Api(), storage);
    addTearDown(controller.dispose);
    await _page(tester, controller);
    expect(find.bySemanticsLabel('Loading Musii profile'), findsOneWidget);
    expect(find.text('You’re signed out'), findsNothing);
    storage.ready.complete(jsonEncode(_session()));
    await tester.pumpAndSettle();
    expect(find.text('@${_profile.username}'), findsWidgets);
  });

  testWidgets('profile scrolls at large text sizes in both themes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final brightness in Brightness.values) {
        final api = _Api()..hasPassword = brightness == Brightness.light;
        final controller = MusiiAccountController(
          api,
          _saved(hasPassword: api.hasPassword),
        );
        addTearDown(controller.dispose);
        await controller.restore();
        await _page(tester, controller, brightness: brightness, scale: 1.8);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Profile picture'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(api.hasPassword ? 'Change Password' : 'Set Password'),
          150,
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('Delete Account'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Account'));
        await tester.pumpAndSettle();
        expect(find.textContaining('permanently deletes'), findsOneWidget);
        expect(api.calls, isNot(contains(ProfileOperation.delete)));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'canceling the photo picker leaves the avatar and sign-out requires confirmation',
    (tester) async {
      final previous = ImagePickerPlatform.instance;
      final picker = _CancelledPicker();
      ImagePickerPlatform.instance = picker;
      addTearDown(() => ImagePickerPlatform.instance = previous);
      final api = _Api();
      final controller = MusiiAccountController(api, _saved());
      addTearDown(controller.dispose);
      await controller.restore();
      await _page(
        tester,
        controller,
        jamNotice: 'Continuing leaves your active Jam.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change Profile Picture'));
      await tester.pumpAndSettle();
      expect(find.text('Remove Profile Picture'), findsNothing);
      await tester.tap(find.text('Choose from Gallery'));
      await tester.pumpAndSettle();
      expect(picker.selections, 1);
      expect(picker.requestedMetadata, isFalse);
      expect(api.calls, isNot(contains(ProfileOperation.avatar)));
      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.textContaining("You haven't set a password"), findsOneWidget);
      expect(
        find.textContaining('Continuing leaves your active Jam.'),
        findsOneWidget,
      );
      expect(find.text('Sign Out Anyway'), findsOneWidget);
      await tester.tap(find.widgetWithText(CupertinoDialogAction, 'Cancel'));
      await tester.pumpAndSettle();
      expect(controller.profile?.userId, _profile.userId);
    },
  );

  testWidgets(
    'Jam uses the saved name field only for an uninitialized profile',
    (tester) async {
      for (final returning in [false, true]) {
        final account = MusiiAccountController(
          _Api(),
          returning ? _saved() : InMemoryCredentialStore(),
        );
        addTearDown(account.dispose);
        await account.restore();
        await account.refresh();
        final jam = _Jam();
        when(() => jam.account).thenReturn(account);
        when(() => jam.joined).thenReturn(false);
        when(() => jam.busy).thenReturn(false);
        when(jam.previousName).thenAnswer((_) async => 'Previously saved');
        when(() => jam.transport)
            .thenReturn(JamTransport(Uri.https('test.invalid')));
        await tester.pumpWidget(
          CupertinoApp(
            home: Builder(
              builder: (context) => CupertinoPageScaffold(
                child: Center(
                  child: CupertinoButton(
                    onPressed: () => showJamSheet(context, jam, create: true),
                    child: const Text('Open setup'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open setup'));
        await tester.pumpAndSettle();
        expect(find.text('Start Jam'), findsOneWidget);
        if (returning) {
          expect(find.text('Starting as'), findsOneWidget);
          expect(find.text(_profile.displayName), findsOneWidget);
          expect(find.byType(CupertinoTextField), findsNothing);
        } else {
          expect(find.byType(CupertinoTextField), findsOneWidget);
          expect(find.text('Previously saved'), findsOneWidget);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    },
  );
}
